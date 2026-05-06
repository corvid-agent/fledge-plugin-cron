#!/bin/bash
set -e
swift build -c release
mkdir -p bin
cp .build/release/fledge-cron bin/
echo "Built bin/fledge-cron"
