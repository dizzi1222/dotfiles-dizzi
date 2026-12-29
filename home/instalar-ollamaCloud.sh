#!/bin/bash
# SETUP RAPIDO OLLAMA LOCAL - SELECTOR INTERACTIVO

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
RED='\033[0;31m'
NC='\033[0m'

MODELS_DIR="/run/media/diego/Marian/ollama_models"

echo -e "${BLUE}📂 Verificando almacenamiento en Marian...${NC}"
if [ -d "/run/media/diego/Marian" ]; then
  mkdir -p "$MODELS_DIR"
  export OLLAMA_MODELS="$MODELS_DIR"
  echo -e "${GREEN}✅ Usando ruta: $OLLAMA_MODELS${NC}"
else
  echo -e "${YELLOW}⚠️  Partición Marian no montada. Usando ruta por defecto (~/.ollama/models)...${NC}"
fi

echo ""
echo -e "${CYAN}═══════════════════════════════════════════════════════════${NC}"
echo -e "${CYAN}🤖 SELECCIONA EL PERFIL DE MODELOS A INSTALAR${NC}"
echo -e "${CYAN}═══════════════════════════════════════════════════════════${NC}"
echo -e "  ${YELLOW}1)${NC} Solo eGPU RX Vega 56 (8GB)   ➜ ${GREEN}qwen3.5:9b${NC} (~6.6 GB)"
echo -e "  ${YELLOW}2)${NC} Solo Portátil GTX 1650 (4GB) ➜ ${GREEN}qwen3.5:4b${NC} (~3.4 GB)"
echo -e "  ${YELLOW}3)${NC} Ambos modelos (Recomendado)  ➜ ${GREEN}9b + 4b${NC}    (~10 GB total)"
echo -e "  ${YELLOW}4)${NC} Salir"
echo ""
read -rp "Elige una opción [1-4]: " opcion

case $opcion in
1)
  echo -e "\n${CYAN}▶ Descargando qwen3.5:9b...${NC}"
  ollama pull qwen3.5:9b
  ;;
2)
  echo -e "\n${CYAN}▶ Descargando qwen3.5:4b...${NC}"
  ollama pull qwen3.5:4b
  ;;
3)
  echo -e "\n${CYAN}▶ [1/2] Descargando qwen3.5:9b...${NC}"
  ollama pull qwen3.5:9b
  echo -e "\n${CYAN}▶ [2/2] Descargando qwen3.5:4b...${NC}"
  ollama pull qwen3.5:4b
  ;;
4)
  echo -e "${YELLOW}Instalación cancelada.${NC}"
  exit 0
  ;;
*)
  echo -e "${RED}❌ Opción inválida.${NC}"
  exit 1
  ;;
esac

echo ""
echo -e "${GREEN}✅ Proceso terminado. Ejecuta 'opencode' y usa '/models' para elegirlo.${NC}"
