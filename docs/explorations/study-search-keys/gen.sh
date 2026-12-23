#!/bin/sh
cd "$(dirname "$0")"
T=$(mktemp -d)
swiftc -parse-as-library render.swift -o $T/render 2>&1 | grep -E "error"
$T/render "$PWD/img" && rm -f img/page.png img/control.png img/key-capsule-plus.png && python3 build.py
