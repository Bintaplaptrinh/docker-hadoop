# Base Hadoop image with Python 3.13
FROM apache/hadoop:3.4.1

USER root

# CentOS 7 is EOL - configure repos to use vault.centos.org
RUN cd /etc/yum.repos.d/ && \
    sed -i 's/mirrorlist/#mirrorlist/g' /etc/yum.repos.d/CentOS-* && \
    sed -i 's|#baseurl=http://mirror.centos.org|baseurl=http://vault.centos.org|g' /etc/yum.repos.d/CentOS-* && \
    yum clean all && \
    yum makecache fast

# Install dependencies for Python 3.13 (CentOS 7 uses yum)
RUN yum install -y \
    gcc \
    gcc-c++ \
    make \
    openssl-devel \
    zlib-devel \
    ncurses-devel \
    readline-devel \
    sqlite-devel \
    gdbm-devel \
    libdb-devel \
    bzip2-devel \
    expat-devel \
    xz-devel \
    libffi-devel \
    libuuid-devel \
    wget \
    curl \
    ca-certificates \
    && yum clean all

# Download and install Python 3.13
RUN wget https://www.python.org/ftp/python/3.13.0/Python-3.13.0.tgz \
    && tar -xf Python-3.13.0.tgz \
    && cd Python-3.13.0 \
    && ./configure --with-ensurepip=install \
    && make -j $(nproc) \
    && make altinstall \
    && cd .. \
    && rm -rf Python-3.13.0 Python-3.13.0.tgz

# Create symbolic links for python3 and python
RUN ln -sf /usr/local/bin/python3.13 /usr/local/bin/python3 \
    && ln -sf /usr/local/bin/python3.13 /usr/local/bin/python \
    && ln -sf /usr/local/bin/pip3.13 /usr/local/bin/pip3 \
    && ln -sf /usr/local/bin/pip3.13 /usr/local/bin/pip

# Verify Python installation
RUN python3 --version && pip3 --version

# Create directories for MapReduce jobs
RUN mkdir -p /app /data

# Set environment variables
ENV HADOOP_HOME=/opt/hadoop
ENV HADOOP_CONF_DIR=/opt/hadoop/etc/hadoop
ENV PATH=$HADOOP_HOME/bin:$HADOOP_HOME/sbin:$PATH

# Copy Hadoop configuration files
COPY core-site.xml $HADOOP_CONF_DIR/core-site.xml
COPY hdfs-site.xml $HADOOP_CONF_DIR/hdfs-site.xml
COPY yarn-site.xml $HADOOP_CONF_DIR/yarn-site.xml
COPY mapred-site.xml $HADOOP_CONF_DIR/mapred-site.xml

# Copy entrypoint script
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

# Ensure proper permissions
RUN chmod 644 $HADOOP_CONF_DIR/*.xml

# Expose common Hadoop ports
EXPOSE 9870 9000 8088 8042 19888

WORKDIR /opt/hadoop

ENTRYPOINT ["/entrypoint.sh"]
CMD ["bash"]
