#!/bin/bash

PORT=3000

while [[ $# -gt 0 ]]; do
  case "$1" in
    -p|--port)
      PORT="$2"
      shift 2
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 1
      ;;
  esac
done


flutter run -d web-server --dart-define=SITEROOT=http://localhost:8080 --dart-define=SCENARIO=eme_chatbot --dart-define=BOT_NAME="EME SalesBot" --web-port=$PORT