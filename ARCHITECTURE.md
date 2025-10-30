# Hadoop Cluster Architecture

## System Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                         Docker Host (Windows)                                │
│                                                                               │
│  ┌────────────────────────────────────────────────────────────────────────┐ │
│  │                      Docker Network: hadoop                             │ │
│  │                                                                          │ │
│  │  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐                 │ │
│  │  │  NameNode    │  │  DataNode    │  │HistoryServer │                 │ │
│  │  │              │  │              │  │              │                 │ │
│  │  │ Port: 9870   │  │ HDFS Storage │  │ Port: 19888  │                 │ │
│  │  │ Port: 9000   │  │              │  │              │                 │ │
│  │  │              │  │              │  │ Job History  │                 │ │
│  │  │ Volumes:     │  │ Volumes:     │  │              │                 │ │
│  │  │ - namenode   │  │ - datanode   │  │ Volumes:     │                 │ │
│  │  │ - ../input   │  │              │  │ - historysvr │                 │ │
│  │  │ - ../scripts │  │              │  │              │                 │ │
│  │  └──────┬───────┘  └──────┬───────┘  └──────────────┘                 │ │
│  │         │                 │                                             │ │
│  │         │                 │                                             │ │
│  │  ┌──────┴─────────────────┴─────┐  ┌──────────────┐                   │ │
│  │  │    ResourceManager           │  │ NodeManager  │                   │ │
│  │  │                               │  │              │                   │ │
│  │  │    Port: 8088                │  │ Port: 8042   │                   │ │
│  │  │    Port: 8030-8032           │  │              │                   │ │
│  │  │                               │  │ Python 3.13  │                   │ │
│  │  │    YARN Scheduler             │  │ Streaming    │                   │ │
│  │  │    Resource Allocation        │  │ Jobs Execute │                   │ │
│  │  │                               │  │              │                   │ │
│  │  │                               │  │ Volumes:     │                   │ │
│  │  │                               │  │ - ../input   │                   │ │
│  │  │                               │  │ - ../scripts │                   │ │
│  │  └───────────────────────────────┘  └──────────────┘                   │ │
│  │                                                                          │ │
│  └──────────────────────────────────────────────────────────────────────────┘ │
│                                                                               │
│  ┌────────────────────────────────────────────────────────────────────────┐ │
│  │                         Host File System                                │ │
│  │                                                                          │ │
│  │  d:\hadoopsetup\                                                        │ │
│  │  ├── docker-hadoop/                                                     │ │
│  │  │   ├── docker-compose.yml                                             │ │
│  │  │   └── base-python/                                                   │ │
│  │  │       ├── Dockerfile (Hadoop 3.4.1 + Python 3.13)                   │ │
│  │  │       ├── *.xml (Hadoop configs)                                     │ │
│  │  │       └── entrypoint.sh                                              │ │
│  │  ├── hadoopMapreduceFile/  ─────► Mounted to /app in containers        │ │
│  │  │   └── etl/                                                           │ │
│  │  │       ├── mapper.py (Python 3.13)                                    │ │
│  │  │       └── reducer.py (Python 3.13)                                   │ │
│  │  └── input/  ─────────────────────► Mounted to /input in NameNode      │ │
│  │      └── population_raw.jsonl                                           │ │
│  └──────────────────────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────────────────────┘
```

## Data Flow for MapReduce Job

```
┌─────────────────────────────────────────────────────────────────────────┐
│                        MapReduce Streaming Job                          │
└─────────────────────────────────────────────────────────────────────────┘

Step 1: Data Upload
┌──────────────┐
│ Host: input/ │
│ population_  │     Upload via       ┌──────────────────┐
│ raw.jsonl    │ ──────────────────► │ HDFS: /data/     │
└──────────────┘   docker cp or       │ wiki/bronze/     │
                   hdfs dfs -put      │ population_raw   │
                                      └──────────────────┘

Step 2: Job Submission
┌──────────────────────────────────────────────────────────┐
│ User executes command on NodeManager:                    │
│                                                           │
│ hadoop jar hadoop-streaming-3.4.1.jar                    │
│   -files mapper.py,reducer.py                            │
│   -input /data/wiki/bronze/population_raw.jsonl         │
│   -output /data/wiki/silver/pop_clean                    │
│   -mapper mapper.py                                      │
│   -reducer reducer.py                                    │
└──────────────────────────────────────────────────────────┘
                        ↓
┌──────────────────────────────────────────────────────────┐
│ ResourceManager receives job                             │
│ - Allocates resources                                    │
│ - Schedules tasks on NodeManager                         │
└──────────────────────────────────────────────────────────┘

Step 3: Map Phase
┌──────────────────────────────────────────────────────────┐
│ NodeManager executes mapper.py (Python 3.13)            │
│                                                           │
│ Input: population_raw.jsonl from HDFS                    │
│ Process: Clean data, add pop_bucket                      │
│ Output: key-value pairs (country → json)                │
└──────────────────────────────────────────────────────────┘
                        ↓
┌──────────────────────────────────────────────────────────┐
│ Shuffle & Sort                                           │
│ - Data sorted by key (country)                           │
│ - Grouped for reducer                                    │
└──────────────────────────────────────────────────────────┘

Step 4: Reduce Phase
┌──────────────────────────────────────────────────────────┐
│ NodeManager executes reducer.py (Python 3.13)           │
│                                                           │
│ Input: Sorted key-value pairs                            │
│ Process: Deduplicate by country                          │
│ Output: Clean JSONL records                              │
└──────────────────────────────────────────────────────────┘
                        ↓
┌──────────────────────────────────────────────────────────┐
│ HDFS: /data/wiki/silver/pop_clean/                      │
│ - part-00000 (output file)                               │
│ - _SUCCESS (completion marker)                           │
└──────────────────────────────────────────────────────────┘

Step 5: Results
┌──────────────────────────────────────────────────────────┐
│ View results:                                             │
│ hdfs dfs -cat /data/wiki/silver/pop_clean/part-00000    │
│                                                           │
│ Or via NameNode Web UI: http://localhost:9870           │
└──────────────────────────────────────────────────────────┘
```

## Component Communication

```
┌─────────────────────────────────────────────────────────────────────────┐
│                         Component Interactions                          │
└─────────────────────────────────────────────────────────────────────────┘

Client (User)
    │
    │ [1] Submit Job
    ↓
NodeManager (Port 8042)
    │
    │ [2] Job Request
    ↓
ResourceManager (Port 8088)
    │
    │ [3] Allocate Resources
    ↓
NodeManager
    │
    │ [4] Read Input Data
    ↓
NameNode (Port 9000)
    │
    │ [5] Get Block Locations
    ↓
DataNode
    │
    │ [6] Read Data Blocks
    ↓
NodeManager
    │
    │ [7] Execute mapper.py (Python 3.13)
    │ [8] Execute reducer.py (Python 3.13)
    ↓
DataNode
    │
    │ [9] Write Output
    ↓
NameNode
    │
    │ [10] Update Metadata
    ↓
HistoryServer (Port 19888)
    │
    │ [11] Store Job History
    ↓
Client (View Results)
```

## Network Ports

```
┌──────────────────┬───────────┬────────────────────────────────┐
│ Component        │ Port      │ Purpose                        │
├──────────────────┼───────────┼────────────────────────────────┤
│ NameNode         │ 9870      │ Web UI (HDFS status)           │
│ NameNode         │ 9000      │ RPC (HDFS operations)          │
├──────────────────┼───────────┼────────────────────────────────┤
│ ResourceManager  │ 8088      │ Web UI (YARN applications)     │
│ ResourceManager  │ 8030      │ Scheduler RPC                  │
│ ResourceManager  │ 8031      │ Resource Tracker RPC           │
│ ResourceManager  │ 8032      │ Client RPC                     │
├──────────────────┼───────────┼────────────────────────────────┤
│ NodeManager      │ 8042      │ Web UI (Node status)           │
├──────────────────┼───────────┼────────────────────────────────┤
│ HistoryServer    │ 19888     │ Web UI (Job history)           │
└──────────────────┴───────────┴────────────────────────────────┘
```

## Storage Architecture

```
┌─────────────────────────────────────────────────────────────────────────┐
│                            Storage Layers                               │
└─────────────────────────────────────────────────────────────────────────┘

Docker Volumes (Persistent):
┌──────────────────────────────────────────────────────────────────────┐
│ hadoop_namenode          → /tmp/hadoop-root/dfs/name                │
│ hadoop_datanode          → /tmp/hadoop-root/dfs/data                │
│ hadoop_historyserver     → /tmp/hadoop-yarn/timeline                │
└──────────────────────────────────────────────────────────────────────┘

Host Bind Mounts (Development):
┌──────────────────────────────────────────────────────────────────────┐
│ ../hadoopMapreduceFile/  → /app (mapper.py, reducer.py)            │
│ ../input/                → /input (population_raw.jsonl)            │
└──────────────────────────────────────────────────────────────────────┘

HDFS Logical Structure:
┌──────────────────────────────────────────────────────────────────────┐
│ /                                                                    │
│ ├── data/                                                            │
│ │   └── wiki/                                                        │
│ │       ├── bronze/       (Raw data)                                │
│ │       │   └── population_raw.jsonl                                │
│ │       ├── silver/       (Cleaned data)                            │
│ │       │   └── pop_clean/                                          │
│ │       │       ├── part-00000                                      │
│ │       │       └── _SUCCESS                                        │
│ │       └── gold/         (Aggregated data)                         │
│ │           └── q1_output/, q2_output/, ...                         │
│ └── tmp/                                                             │
│     └── hadoop-yarn/     (Temporary job files)                      │
└──────────────────────────────────────────────────────────────────────┘
```

## Technology Stack

```
┌─────────────────────────────────────────────────────────────────────────┐
│                          Technology Stack                               │
└─────────────────────────────────────────────────────────────────────────┘

Base Layer:
  └─ Docker (Containerization)
     └─ Docker Compose (Orchestration)

Container Image:
  └─ apache/hadoop:3.4.1 (Official Hadoop)
     ├─ Java 11 (Hadoop runtime)
     ├─ Python 3.13.0 (Compiled from source)
     └─ Hadoop 3.4.1
        ├─ HDFS (Distributed file system)
        ├─ YARN (Resource manager)
        ├─ MapReduce (Processing framework)
        └─ Streaming (Python integration)

Application Layer:
  └─ Python 3.13 Scripts
     ├─ mapper.py (Map function)
     └─ reducer.py (Reduce function)

Management Layer:
  └─ PowerShell Scripts
     ├─ run-mapreduce.ps1 (Job execution)
     ├─ validate.ps1 (Validation)
     └─ test-complete.ps1 (E2E testing)
```

## Resource Allocation

```
┌─────────────────────────────────────────────────────────────────────────┐
│                         Resource Configuration                          │
└─────────────────────────────────────────────────────────────────────────┘

YARN Resources (Per NodeManager):
  ├─ Total Memory: 4096 MB
  ├─ Total vCores: 2
  └─ Containers: Dynamic allocation

MapReduce Task Resources:
  ├─ Map Task Memory: 1024 MB
  ├─ Reduce Task Memory: 2048 MB
  └─ Task vCores: 1 (default)

Docker Container Limits:
  └─ No hard limits (uses host resources as needed)

Recommended Host Resources:
  ├─ RAM: 8 GB minimum
  ├─ CPU: 4 cores recommended
  └─ Disk: 20 GB free space
```

## Deployment Model

```
Development Setup (Current):
┌──────────────────────────────────────────────────────────────────────┐
│ Single Host                                                          │
│ ├─ All containers on one machine                                    │
│ ├─ HDFS replication: 1                                              │
│ ├─ Single DataNode                                                  │
│ └─ Single NodeManager                                               │
└──────────────────────────────────────────────────────────────────────┘

Production Considerations:
┌──────────────────────────────────────────────────────────────────────┐
│ Multi-Host Cluster (Future Enhancement)                             │
│ ├─ Multiple DataNodes                                               │
│ ├─ Multiple NodeManagers                                            │
│ ├─ HDFS replication: 3                                              │
│ ├─ High availability for NameNode                                   │
│ └─ Dedicated ResourceManager                                        │
└──────────────────────────────────────────────────────────────────────┘
```

---

*This architecture supports the complete MapReduce workflow with Python 3.13*
*All components communicate over the internal Docker network*
*Web UIs accessible from host machine for monitoring*
