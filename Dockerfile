FROM crashvb/base:26.04-202612221448@sha256:a5c16f305472bbb959ec35942b025033771c9ff1771fe1ea85e443622ebb10b9 AS builder
ARG python_version=3.14.7
ENV PYENV_ROOT=/usr/local/share/python
RUN docker-apt \
	build-essential \
	curl \
	git-core \
	libbz2-dev \
	libffi-dev \
	liblzma-dev \
	libncursesw5-dev \
	libreadline-dev \
	libsqlite3-dev \
	libssl-dev \
	libxml2-dev \
	libxmlsec1-dev \
	llvm \
	make \
	tk-dev \
	wget \
	xz-utils \
	zlib1g-dev && \
	git clone https://github.com/pyenv/pyenv.git "${PYENV_ROOT}"
# https://bugs.launchpad.net/ubuntu/+source/rust-coreutils/+bug/2171960
RUN sed --in-place 's|^#!/usr/bin/env bash$|#!/bin/bash|' \
	"${PYENV_ROOT}"/libexec/* \
	"${PYENV_ROOT}"/plugins/python-build/bin/*
RUN PATH="${PYENV_ROOT}/bin:${PYENV_ROOT}/shims:${PATH}" pyenv install ${python_version}


FROM crashvb/base:26.04-202612221448@sha256:a5c16f305472bbb959ec35942b025033771c9ff1771fe1ea85e443622ebb10b9
ARG org_opencontainers_image_created=undefined
ARG org_opencontainers_image_revision=undefined
ARG python_version=3.14.7
LABEL \
	org.opencontainers.image.authors="Richard Davis <crashvb@gmail.com>" \
	org.opencontainers.image.base.digest="sha256:a5c16f305472bbb959ec35942b025033771c9ff1771fe1ea85e443622ebb10b9" \
	org.opencontainers.image.base.name="crashvb/base:26.04-202612221448" \
	org.opencontainers.image.created="${org_opencontainers_image_created}" \
	org.opencontainers.image.description="Image containing ansible." \
	org.opencontainers.image.licenses="Apache-2.0" \
	org.opencontainers.image.source="https://github.com/crashvb/ansible-docker" \
	org.opencontainers.image.revision="${org_opencontainers_image_revision}" \
	org.opencontainers.image.title="crashvb/ansible" \
	org.opencontainers.image.url="https://github.com/crashvb/ansible-docker"

# Install packages, download files ...
ENV \
	LANG=C.UTF-8 \
	LC_ALL=C.UTF-8 \
	PYENV_ROOT=/usr/local/share/python
ENV PATH="${PYENV_ROOT}/versions/${python_version}/bin:${PYENV_ROOT}/bin:${PYENV_ROOT}/shims:${PATH}"
COPY --from=builder ${PYENV_ROOT} ${PYENV_ROOT}
RUN echo "#!/bin/bash" >> /etc/profile.d/pyenv.sh && \
	echo "export PYENV_ROOT=\"${PYENV_ROOT}\"" >> /etc/profile.d/pyenv.sh && \
	echo "export PATH=\"\${PYENV_ROOT}/versions/${python_version}/bin:\${PYENV_ROOT}/bin:\${PYENV_ROOT}/shims:\${PATH}\"" >> /etc/profile.d/pyenv.sh
# hadolint ignore=DL3013
RUN docker-apt git-core jq openssh-client sshpass && \
	pyenv global ${python_version} && \
	python -m pip install --no-cache-dir --upgrade pip wheel && \
	python -m pip install --no-cache-dir \
		ansible==15.0.0a1 \
		https://github.com/ansible/ansible/archive/refs/tags/v2.22.0b1.tar.gz \
		yq

# Configure: ansible
ENV \
	ANISBLE_BECOME_FLAGS="--preserve-env=SSH_AUTH_SOCK" \
	ANISBLE_ROLES_PATH=/etc/ansible/roles \
	ANSIBLE_SSH_COMMON_ARGS="-o ControlPersist=no -o ForwardAgent=yes"
COPY ansible* /usr/local/bin/
RUN useradd --create-home ansible --shell=/bin/bash && \
	install --group=ansible --mode=0644 --owner=ansible /dev/null /home/ansible/.bashrc && \
	sed --expression='s/31m/34m/g' /root/.bashrc > /home/ansible/.bashrc && \
	echo "source /etc/profile.d/pyenv.sh" >> /home/ansible/.bashrc && \
	install --directory --group=ansible --mode=0755 --owner=ansible /home/ansible/.ssh && \
	install --directory --group=root --mode=0755 --owner=root /etc/ansible/hosts /etc/ansible/roles && \
	printf "[localhost]\nlocalhost\n" > /etc/ansible/hosts/hosts.localhost

# Configure: entrypoint
COPY entrypoint.ansible /etc/entrypoint.d/ansible
