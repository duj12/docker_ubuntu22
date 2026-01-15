# Dockerfile
FROM nvidia/cuda:12.8.1-cudnn-devel-ubuntu22.04

# 设置环境变量避免交互式安装
ENV DEBIAN_FRONTEND=noninteractive

# 安装基础工具
RUN apt-get update && apt-get install -y \
    wget \
    curl \
    git \
    vim \
    nfs-common \
    cifs-utils \
    build-essential \
    libgl1-mesa-glx \
    libglib2.0-0 \
    libssl-dev \
    libffi-dev \
    libxml2-dev \
    libxslt1-dev \
    zlib1g-dev \
    sudo \
    ffmpeg \
    libsm6 \
    libxext6 \
    htop \
    tmux \
    tree \
    software-properties-common \
    apt-transport-https \
    ca-certificates \
    gnupg \
    lsb-release \
    && rm -rf /var/lib/apt/lists/*

# 创建一个通用的用户创建脚本
RUN echo '#!/bin/bash\n\
create_user() {\n\
    local username="$1"\n\
    local uid="$2"\n\
    local gid="$3"\n\
    if ! id -u $username >/dev/null 2>&1; then\n\
        groupadd -g $gid $username\n\
        useradd -m -u $uid -g $gid -s /bin/bash $username\n\
        usermod -aG sudo $username\n\
        echo "$username ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers.d/$username\n\
        chmod 0440 /etc/sudoers.d/$username\n\
    fi\n\
}\n\
\n\
# 如果环境变量存在，创建用户\n\
if [ -n "$DOCKER_USER" ] && [ -n "$DOCKER_UID" ] && [ -n "$DOCKER_GID" ]; then\n\
    create_user "$DOCKER_USER" "$DOCKER_UID" "$DOCKER_GID"\n\
fi\n\
\n\
exec "$@"' > /entrypoint.sh && \
    chmod +x /entrypoint.sh

# 设置 NVIDIA 容器工具包环境变量
ENV NVIDIA_VISIBLE_DEVICES all
ENV NVIDIA_DRIVER_CAPABILITIES all

# 设置默认工作目录
WORKDIR /workspace

# 设置入口点
ENTRYPOINT ["/entrypoint.sh"]
CMD ["/bin/bash"]