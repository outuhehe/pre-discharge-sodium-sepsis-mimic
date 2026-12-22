# ============================================================
# Dockerfile — a reproduction image aligned with env/renv.lock
#
# Build, with the project root as the build context:
#   docker build -f env/Dockerfile -t mimic-sodium:v1 .
# Run the environment self-check only:
#   docker run --rm mimic-sodium:v1 Rscript env/check_env.R
# ============================================================
FROM rocker/r-ver:4.6.1

ENV DEBIAN_FRONTEND=noninteractive \
    RENV_PATHS_ROOT=/opt/renv \
    MIMIC_PROJ=/work

# System libraries: DBI/RPostgres need libpq; rms/Hmisc need libxml2/libcurl;
# the ggplot2 device needs cairo and fonts; png/tiff/jpeg serve ggsave
RUN apt-get update && apt-get install -y --no-install-recommends \
        libpq-dev postgresql-client \
        libxml2-dev libcurl4-openssl-dev libssl-dev \
        libfontconfig1-dev libfreetype6-dev libharfbuzz-dev libfribidi-dev \
        libpng-dev libtiff5-dev libjpeg-dev \
        locales && \
    sed -i 's/# en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen && locale-gen && \
    rm -rf /var/lib/apt/lists/*

ENV LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 TZ=Asia/Shanghai

# renv itself is not pinned; it only installs packages from the lock
RUN R -q -e 'install.packages("renv", repos = "https://cloud.r-project.org")'

WORKDIR /work
COPY env/renv.lock /work/env/renv.lock
RUN R -q -e 'renv::restore(lockfile = "/work/env/renv.lock", prompt = FALSE)'

COPY . /work

# Self-check: the R version and all 119 package versions must match the lock
RUN Rscript env/check_env.R

CMD ["Rscript", "env/check_env.R"]