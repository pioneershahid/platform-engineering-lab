#!/usr/bin/env bash
# Portfolio example checks for the reusable Actions workflow.
set -euo pipefail
docker run --rm -v "$PWD/examples/portfolio:/source:ro" php:8.2-cli \
  sh -ec 'php -l /source/index.php && php /source/index.php | grep -Fq "Portfolio delivery example"'
