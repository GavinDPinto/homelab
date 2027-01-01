# Copy the tools out of their official images
FROM hashicorp/terraform:1.17.3 AS terraform
FROM 1password/op:2.43.0 AS op

FROM python:3.13-slim-trixie
LABEL org.opencontainers.image.source=https://github.com/GavinDPinto/homelab

RUN apt-get update \
 && apt-get install -y --no-install-recommends git openssh-client \
 && rm -rf /var/lib/apt/lists/*

COPY --from=terraform /bin/terraform /usr/local/bin/terraform
COPY --from=op /usr/local/bin/op /usr/local/bin/op

COPY requirements.txt /tmp/requirements.txt
RUN pip install --no-cache-dir -r /tmp/requirements.txt

# Not root: same user ID as my WSL user, so files in the repo keep the right owner
RUN useradd --create-home --uid 1000 --shell /bin/bash homelab \
 && install -d -m 700 -o homelab -g homelab /home/homelab/.ssh
USER homelab
WORKDIR /homelab
CMD ["bash"]