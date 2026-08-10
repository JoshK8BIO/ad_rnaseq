# Project 1 environment.
# Base pinned to a specific Bioconductor release (ships R 4.6.1 + the system
# libraries Bioconductor packages compile against). The tag IS the reproducibility
# guarantee; do not change it casually.
FROM bioconductor/bioconductor_docker:RELEASE_3_23

# renv drives package installation so versions are locked in renv.lock (the
# reviewable build recipe). We install renv here, then restore inside the project.
#
# Rationale (see DECISIONS.md): container pins the built result, renv pins the
# recipe. renv.lock is committed; the renv library is gitignored and rebuilt on
# restore.

RUN R -q -e "install.packages('renv', repos = 'https://cloud.r-project.org')"

WORKDIR /home/rstudio/project1

# When packages are finalised, uncomment to bake them into the image so the
# container is self-contained (otherwise restore at runtime with a mounted cache):
# COPY renv.lock renv.lock
# RUN R -q -e "renv::restore()"

# Interactive analysis is done via RStudio Server (already provided by the base
# image) using a bind mount, e.g.:
#   docker run --rm -p 8787:8787 -e PASSWORD=changeme \
#     -v ~/project1_ad_rnaseq:/home/rstudio/project1 <image>
# The mounted folder is permanent (host); the container is disposable.
