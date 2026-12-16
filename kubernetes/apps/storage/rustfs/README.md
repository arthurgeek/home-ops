# RustFS on TrueNAS

TrueNAS runs RustFS and stores the cluster's backups. Flux manages the
Kubernetes Service and HTTPS routes that connect clients to RustFS.

Kopiur signs S3 requests using the Service hostname. Keeping that hostname
stable lets the storage backend move without changing backup clients.
