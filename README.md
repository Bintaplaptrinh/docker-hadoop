# Docker Hadoop (Python-ready)

A minimal, self-contained Hadoop 3.4.1 cluster for local development, with Python 3.13 preinstalled in the base image. After cloning this folder, you can build and start the cluster with just two commands.

## What you get

- Hadoop 3.4.1 services:
  - NameNode (9870, 9000)
  - DataNode
  - ResourceManager (8088)
  - NodeManager (8042)
  - HistoryServer (19888)
- Python 3.13.0 available inside containers (built from source in the base image)
- Two bind mounts to simplify working with code/data:
  - `./hadoopMapreduceFile` → `/app`
  - `./input` → `/input`

## Requirements

- Docker and Docker Compose (Docker Desktop on Windows/macOS or Docker Engine on Linux)

## Quick start (2 commands)

From this folder (`docker-hadoop`):

```powershell
# 1) Build images
docker-compose build

# 2) Start the cluster
docker-compose up -d
```

Optional:
```powershell
# Check containers
docker-compose ps
```

Then open the UIs:
- NameNode: http://localhost:9870
- ResourceManager: http://localhost:8088
- HistoryServer: http://localhost:19888

## Folder layout

- `docker-compose.yml` – Defines the 5 Hadoop services
- `base-python/` – Base image that extends `apache/hadoop:3.4.1`, installs Python 3.13, and sets Hadoop configs
  - `core-site.xml`, `hdfs-site.xml`, `mapred-site.xml`, `yarn-site.xml` – Hadoop configuration
  - `entrypoint.sh` – Container entrypoint
  - `Dockerfile` – Builds Python and sets up Hadoop configs
- `hadoopMapreduceFile/` – Your local app/code directory mounted to `/app` inside containers (empty by default)
- `input/` – Local input data mounted to `/input` inside containers (empty by default)

## Versions

- Hadoop base image: `apache/hadoop:3.4.1`
- Python: `3.13.0`

## Notes

- This setup focuses on a lightweight local cluster with Python available in the containers. You can copy or bind-map your Python streaming scripts or other artifacts into `./hadoopMapreduceFile` to use them inside the cluster at `/app`.
- Named volumes are used for HDFS storage so container restarts don’t wipe HDFS metadata by default.
- If you prefer the one-liner, you can also do `docker-compose up -d --build` instead of the two-step build + up.

## Stop and clean up

```powershell
# Stop containers
docker-compose down

# Remove named volumes (warning: deletes HDFS data)
docker volume rm docker-hadoop_hadoop_namenode docker-hadoop_hadoop_datanode docker-hadoop_hadoop_historyserver
```