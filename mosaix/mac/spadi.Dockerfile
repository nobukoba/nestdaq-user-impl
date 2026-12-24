ARG BASE=mosaix-local/spadi-devel-daq:0602b3822bcc
FROM ${BASE}
RUN dnf -y --setopt=install_weak_deps=False install emacs-nox zstd && dnf clean all
ENV TERM=xterm-256color
