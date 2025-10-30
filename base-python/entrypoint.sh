#!/bin/bash
set -e

# Format NameNode if needed
if [ ! -d "/tmp/hadoop-root/dfs/name/current" ]; then
  echo "Formatting NameNode..."
  hdfs namenode -format -force -clusterID hadoop-cluster
fi

# Execute the command passed to the script
exec "$@"
