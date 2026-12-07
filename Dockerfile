FROM steamcmd/steamcmd:ubuntu-22

# 32-bit srcds. Do not use Ubuntu 24+ (steamcmd:latest): i386 time_t is 64-bit there
# and ncurses5 is gone, which segfaults at startup. See https://dystopia-game.com/serverguide.php
ARG DEBIAN_FRONTEND=noninteractive
RUN dpkg --add-architecture i386 \
 && apt-get update \
 && apt-get install -y --no-install-recommends \
      libc6:i386 \
      libstdc++6:i386 \
      lib32gcc-s1 \
      libcurl3-gnutls:i386 \
      libncurses5:i386 \
      libtinfo5:i386 \
      libsdl2-2.0-0:i386 \
      ca-certificates \
 && rm -rf /var/lib/apt/lists/*

RUN useradd -m -d /home/steamsrv -s /bin/bash steamsrv \
 && chown -R steamsrv:steamsrv /home/steamsrv

USER steamsrv
WORKDIR /home/steamsrv
ENV HOME=/home/steamsrv

# Steam buildid of app 17585, set by CI. A new value invalidates the cached install layer below,
# otherwise a rebuild would reuse the old game files.
ARG DYS_BUILDID=unknown
# Steam branch of app 17585: public (default) or a beta such as release_candidate
ARG STEAM_BRANCH=public
LABEL dystopia.buildid=$DYS_BUILDID \
      dystopia.branch=$STEAM_BRANCH

# app_info_update avoids "Missing configuration" on fresh -beta installs; retry for steamcmd's flaky first runs
RUN echo "Installing Dystopia server build ${DYS_BUILDID} (branch ${STEAM_BRANCH})" \
 && for attempt in 1 2 3; do \
      /usr/bin/steamcmd +force_install_dir /home/steamsrv/dystopia +login anonymous +app_info_update 1 \
        +app_update 17585 -beta "${STEAM_BRANCH}" validate +quit || true; \
      test -x /home/steamsrv/dystopia/bin/linux32/srcds && break; \
      echo "Steam install attempt ${attempt} failed, retrying"; \
    done \
 && test -d /home/steamsrv/dystopia/dystopia || { echo "ERROR: Steam install failed - /home/steamsrv/dystopia/dystopia not found"; exit 1; } \
 && test -x /home/steamsrv/dystopia/bin/linux32/srcds || { echo "ERROR: bin/linux32/srcds missing after Steam install"; ls -la /home/steamsrv/dystopia /home/steamsrv/dystopia/bin /home/steamsrv/dystopia/bin/linux32; exit 1; }

USER root
# Fail the build if a system library is still missing (same check as the server guide)
RUN missing="$(LD_LIBRARY_PATH=/home/steamsrv/dystopia/bin/linux32:/home/steamsrv/dystopia/bin \
      ldd /home/steamsrv/dystopia/bin/linux32/*_srv.so 2>/dev/null | grep -i 'not found' || true)" \
 && if [ -n "$missing" ]; then echo "ERROR: missing 32-bit libraries:" >&2; echo "$missing" >&2; exit 1; fi

USER steamsrv
ENV LD_LIBRARY_PATH=/home/steamsrv/dystopia/bin/linux32:/home/steamsrv/dystopia/bin

RUN mkdir -p /home/steamsrv/.steam/sdk32 \
 && ln -s /home/steamsrv/dystopia/bin/linux32/steamclient.so /home/steamsrv/.steam/sdk32/steamclient.so

WORKDIR /home/steamsrv/dystopia/bin/linux32

EXPOSE 27015
EXPOSE 27015/udp

ENTRYPOINT []
# App 17585 ships bin/linux32/srcds, not srcds_run. Absolute -game path is required (server guide §4).
CMD ["./srcds", "-game", "/home/steamsrv/dystopia/dystopia", "-console", "-port", "27015", "+maxplayers", "32", "-ip", "0.0.0.0", "+map", "dys_vaccine", "+exec", "server.cfg", "+log", "on"]
