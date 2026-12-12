"""Single-model Portuguese ASR for the Home Assistant Wyoming integration."""
import asyncio
import os
from concurrent.futures import ThreadPoolExecutor

import numpy as np
import openvino as ov
import openvino_genai as gen
import webrtcvad
from wyoming.asr import Transcript, Transcribe
from wyoming.audio import AudioChunk, AudioStart, AudioStop
from wyoming.error import Error
from wyoming.info import AsrModel, AsrProgram, Attribution, Describe, Info
from wyoming.server import AsyncEventHandler, AsyncServer

MODEL = "whisper-small-int8-ov"
SOURCE = Attribution(name="OpenVINO", url="https://huggingface.co/OpenVINO/" + MODEL)
INFO = Info(asr=[AsrProgram(
    name="Whisper OpenVINO", attribution=SOURCE, installed=True,
    description="Local Portuguese speech recognition", version="1.0",
    models=[AsrModel(name=MODEL, attribution=SOURCE, installed=True,
                     description="Whisper Small INT8", version="5b831719", languages=["pt", "pt-BR"])],
)])
MAX_BYTES = 30 * 16000 * 2


# Balance AC vocabulary with other requests and an explicit room.
INITIAL_PROMPT = (
    "Que horas são? Liga a luz. Desliga a televisão. Liga o ar da sala. "
    "Desliga o ar-condicionado. Sem vento. WindFree. Oscilação. "
    "Modo silencioso. Temperatura do quarto. Suíte e escritório."
)


def has_speech(audio):
    # Each request starts with fresh VAD state. Avoid priming Whisper with
    # commands for silence, short transients, or steady background noise.
    vad = webrtcvad.Vad(2)
    frame_bytes = 640  # 20 ms of 16 kHz PCM16
    levels = []
    for offset in range(0, len(audio) - frame_bytes + 1, frame_bytes):
        frame = audio[offset:offset + frame_bytes]
        if vad.is_speech(frame, 16000):
            samples = np.frombuffer(frame, dtype="<i2").astype("float32")
            levels.append(np.dot(samples, samples))
    if len(levels) < 10:
        return False
    low, high = np.percentile(levels, (10, 90))
    return high > 2 * low


class Handler(AsyncEventHandler):
    def __init__(self, reader, writer, recognize):
        super().__init__(reader, writer)
        self.recognize = recognize
        self.audio = bytearray()

    async def handle_event(self, event):
        if Describe.is_type(event.type):
            await self.write_event(INFO.event())
            return False
        if Transcribe.is_type(event.type) or AudioStart.is_type(event.type):
            self.audio.clear()
        elif AudioChunk.is_type(event.type):
            chunk = AudioChunk.from_event(event)
            if (chunk.rate, chunk.width, chunk.channels) != (16000, 2, 1):
                await self.write_event(Error(text="Expected 16 kHz mono PCM16").event())
                return False
            if len(self.audio) + len(chunk.audio) > MAX_BYTES:
                await self.write_event(Error(text="Maximum speech length is 30 seconds").event())
                return False
            self.audio.extend(chunk.audio)
        elif AudioStop.is_type(event.type):
            if not self.audio or len(self.audio) % 2:
                await self.write_event(Error(text="Invalid PCM data").event())
                return False
            try:
                result = await self.recognize(self.audio)
            except RuntimeError:
                await self.write_event(Error(text="GPU transcription failed").event())
                return False
            await self.write_event(Transcript(text=result).event())
            return False
        return True


def main():
    print("ASR device:", ov.Core().get_property("GPU", "FULL_DEVICE_NAME"), flush=True)
    pipeline = gen.WhisperPipeline(os.getenv("MODEL_DIR", "/data/model"), "GPU")

    def transcribe(audio):
        if not has_speech(audio):
            return ""
        samples = np.frombuffer(audio, dtype="<i2").astype("float32") / 32768
        return str(pipeline.generate(samples, language="<|pt|>", task="transcribe",
                                     initial_prompt=INITIAL_PROMPT, max_new_tokens=112)).strip()

    # Only one inference may use the pipeline at a time. Keep discovery responsive.
    with ThreadPoolExecutor(max_workers=1) as worker:
        async def recognize(audio):
            return await asyncio.get_running_loop().run_in_executor(worker, transcribe, audio)

        server = AsyncServer.from_uri(os.getenv("URI", "tcp://0.0.0.0:10300"))
        asyncio.run(server.run(lambda r, w: Handler(r, w, recognize)))


if __name__ == "__main__":
    main()
