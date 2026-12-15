# Kubernetes event history

In Grafana Explore, select `victoria-logs` and set the time range. The shared
VictoriaLogs store has a 90-day retention period. This LogsQL query shows
Warning events from every namespace, including updates to existing Events.

```logsql
kubernetes.pod_labels.app.kubernetes.io/name:="kubernetes-events" type:="Warning"
| uniq by (metadata.uid, metadata.resourceVersion, metadata.namespace,
    involvedObject.kind, involvedObject.name, reason, _msg,
    count, series.count, series.lastObservedTime, lastTimestamp,
    eventTime, metadata.creationTimestamp)
```

Remove the type filter to include Normal events. To narrow the results, add
filters such as `metadata.namespace:="media"` or `reason:="Unhealthy"` before
the pipe. The pod namespace belongs to the collector.

The watcher replays Events still in the API at startup. The query collapses
replayed copies of the same UID and resource version. Log time reflects
collection, so check `series.lastObservedTime`, `lastTimestamp`, `eventTime`,
then `metadata.creationTimestamp` in that order for the latest occurrence.
For repeated events, `series.count` or `count` is cumulative per UID. Use
the difference between successive values when counting new occurrences.
Events that expire while the watcher is offline cannot be recovered.
