#!/bin/bash

# Definir la ruta base
BASE_DIR="/home/nawi/Desktop/nfc_food_structure-deck/nutritap"

echo "Creando estructura de proyecto en: $BASE_DIR"

# 1. Crear directorios
mkdir -p "$BASE_DIR/apps/web/app/t/[tagId]"
mkdir -p "$BASE_DIR/apps/web/app/api/generate-menu"
mkdir -p "$BASE_DIR/apps/web/app/dashboard"
mkdir -p "$BASE_DIR/apps/web/public/icons"
mkdir -p "$BASE_DIR/apps/python-worker/scoring"
mkdir -p "$BASE_DIR/packages/supabase-client"
mkdir -p "$BASE_DIR/packages/ui"
mkdir -p "$BASE_DIR/packages/config"
mkdir -p "$BASE_DIR/n8n/workflows"
mkdir -p "$BASE_DIR/supabase/migrations"

# 2. Crear archivos vacíos
touch "$BASE_DIR/apps/web/app/api/generate-menu/route.ts"
touch "$BASE_DIR/apps/web/app/manifest.ts"
touch "$BASE_DIR/apps/web/public/sw.js"
touch "$BASE_DIR/apps/web/next.config.js"
touch "$BASE_DIR/apps/python-worker/main.py"
touch "$BASE_DIR/apps/python-worker/requirements.txt"
touch "$BASE_DIR/n8n/workflows/generate-menu.json"
touch "$BASE_DIR/n8n/workflows/nfc-tag-resolver.json"
touch "$BASE_DIR/supabase/seed.sql"
touch "$BASE_DIR/turbo.json"
touch "$BASE_DIR/pnpm-workspace.yaml"

echo "¡Estructura creada exitosamente!"
