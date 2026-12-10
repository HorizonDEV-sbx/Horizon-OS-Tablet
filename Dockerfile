# Strumenti per costruire Horizon OS Tablet (Ubuntu Touch 24.04 + Halium 9) — arm64 nativo:
# sul Mac Apple Silicon gira senza emulazione, anche il chroot del sistema del tablet.
FROM ubuntu:24.04
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      bc bison build-essential ca-certificates cpio curl wget git fakeroot flex kmod libelf-dev libssl-dev \
      lz4 python3 python-is-python3 python3-pil python3-cryptography sudo unzip zip xz-utils zstd \
      e2fsprogs android-sdk-libsparse-utils jq rsync file librsvg2-bin fonts-noto-core \
      dwarves libbpf-dev qemu-utils binutils-aarch64-linux-gnu gcc-arm-linux-gnueabi \
    && rm -rf /var/lib/apt/lists/*
# python2: gli script MediaTek del kernel (tools/dct/DrvGen.py) sono ancora in Python 2 e Ubuntu 24.04 non lo ha più.
# /usr/bin/python resta python3; il kernel usa python2 con python=/opt/python2/bin/python2 (10-kernel.sh).
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends zlib1g-dev \
    && curl -fsSL https://www.python.org/ftp/python/2.7.18/Python-2.7.18.tgz -o /tmp/py2.tgz \
    && echo "da3080e3b488f648a3d7a4560ddee895284c3380b11d6de75edb986526b9a814  /tmp/py2.tgz" | sha256sum -c - \
    && tar -xzf /tmp/py2.tgz -C /tmp && cd /tmp/Python-2.7.18 \
    && ./configure --prefix=/opt/python2 >/dev/null && make -j"$(nproc)" >/tmp/m.log 2>&1 && make install >/tmp/i.log 2>&1 \
    && cd / && rm -rf /tmp/Python-2.7.18 /tmp/py2.tgz \
    && rm -rf /var/lib/apt/lists/*
# busybox statico arm64: va dentro lo zip per TWRP (strumenti uguali in ogni TWRP)
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends busybox-static \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /src
