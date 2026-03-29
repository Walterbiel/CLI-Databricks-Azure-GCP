#!/bin/bash
# =============================================================
# 01_instalacao_configuracao.sh
# Azure CLI — Instalação e Configuração Inicial
#
# Objetivo: Instalar a Azure CLI no seu sistema operacional
#           e configurar comportamentos padrão.
#
# Sistemas suportados:
#   - Ubuntu / Debian
#   - macOS (com Homebrew)
#   - Windows via WSL2 (Ubuntu)
#   - Qualquer sistema com Python (via pip)
# =============================================================

# =============================================================
# PARTE 1 — INSTALAÇÃO
# =============================================================

# ---------------------------------------------------------------
# OPÇÃO A — Ubuntu / Debian (recomendado para WSL2 e servidores)
# ---------------------------------------------------------------
# Este script oficial da Microsoft detecta a versão do Ubuntu
# e instala a Azure CLI via repositório apt gerenciado pela Microsoft
install_ubuntu() {
    echo "Instalando Azure CLI no Ubuntu/Debian..."

    # Atualiza lista de pacotes
    sudo apt-get update

    # Instala dependências necessárias para usar repositórios HTTPS
    sudo apt-get install -y ca-certificates curl apt-transport-https lsb-release gnupg

    # Baixa e executa o script oficial de instalação da Microsoft
    # O -sL faz o download silencioso e segue redirects
    curl -sL https://aka.ms/InstallAzureCLIDeb | sudo bash

    echo "Azure CLI instalada com sucesso no Ubuntu."
}

# ---------------------------------------------------------------
# OPÇÃO B — macOS com Homebrew
# ---------------------------------------------------------------
install_macos() {
    echo "Instalando Azure CLI no macOS..."

    # Verifica se o Homebrew está instalado
    if ! command -v brew &> /dev/null; then
        echo "Homebrew não encontrado. Instale em: https://brew.sh"
        exit 1
    fi

    # Atualiza o Homebrew antes de instalar
    brew update

    # Instala a Azure CLI via Homebrew
    brew install azure-cli

    echo "Azure CLI instalada com sucesso no macOS."
}

# ---------------------------------------------------------------
# OPÇÃO C — Via pip (Python) — funciona em qualquer sistema
# Útil quando você já tem Python instalado e quer manter tudo no pip
# ---------------------------------------------------------------
install_pip() {
    echo "Instalando Azure CLI via pip..."

    # Verifica se o pip está disponível
    if ! command -v pip &> /dev/null; then
        echo "pip não encontrado. Instale o Python 3.8+ primeiro."
        exit 1
    fi

    # Instala a Azure CLI como pacote Python
    pip install azure-cli

    echo "Azure CLI instalada via pip."
}

# =============================================================
# PARTE 2 — VERIFICAÇÃO DA INSTALAÇÃO
# =============================================================

verificar_instalacao() {
    echo ""
    echo "=== Verificando instalação da Azure CLI ==="

    # Verifica se o comando 'az' está disponível no PATH
    if command -v az &> /dev/null; then
        echo "✓ Azure CLI encontrada!"

        # Exibe a versão instalada — importante para compatibilidade
        az --version

    else
        echo "✗ Azure CLI NÃO encontrada no PATH."
        echo "  Tente reiniciar o terminal ou verifique a instalação."
        exit 1
    fi
}

# =============================================================
# PARTE 3 — CONFIGURAÇÃO INICIAL
# =============================================================

configurar_az() {
    echo ""
    echo "=== Configurando comportamentos padrão da Azure CLI ==="

    # -------------------------------------------------------
    # Configurar grupo de recursos padrão
    # Isso evita ter que digitar --resource-group em todo comando
    # -------------------------------------------------------
    # az configure --defaults group=MEU-RESOURCE-GROUP

    # -------------------------------------------------------
    # Configurar região padrão (localização dos recursos)
    # Regiões no Brasil:
    #   brazilsouth    — São Paulo
    #   brazilsoutheast — Rio de Janeiro (menor)
    # -------------------------------------------------------
    # az configure --defaults location=brazilsouth

    # -------------------------------------------------------
    # Configurar formato de saída padrão
    # Opções: json (default), table, tsv, yaml, jsonc
    # - json: mais completo, bom para scripts
    # - table: fácil de ler no terminal
    # - tsv: tab-separated, bom para pipelines
    # -------------------------------------------------------
    az configure --defaults output=table

    # -------------------------------------------------------
    # Desabilitar telemetria (opcional — para privacidade)
    # Por padrão a Microsoft coleta dados anônimos de uso
    # -------------------------------------------------------
    az configure --defaults core.collect_telemetry=false

    # -------------------------------------------------------
    # Ver todas as configurações atuais
    # -------------------------------------------------------
    echo ""
    echo "Configurações atuais:"
    az configure --list-defaults

    echo ""
    echo "✓ Configuração concluída!"
}

# =============================================================
# PARTE 4 — EXTENSÕES ÚTEIS PARA DADOS
# =============================================================

instalar_extensoes() {
    echo ""
    echo "=== Instalando extensões úteis para dados ==="

    # Extensão para Azure Data Factory
    # Permite comandos 'az datafactory' completos
    az extension add --name datafactory 2>/dev/null || echo "datafactory já instalada"

    # Extensão para Azure Synapse Analytics
    # Permite comandos 'az synapse' completos
    az extension add --name synapse 2>/dev/null || echo "synapse já instalada"

    # Extensão para Azure Machine Learning
    # Útil para MLOps e deploy de modelos
    az extension add --name ml 2>/dev/null || echo "ml já instalada"

    # Listar todas as extensões instaladas
    echo ""
    echo "Extensões instaladas:"
    az extension list --output table
}

# =============================================================
# PARTE 5 — ATUALIZAÇÃO
# =============================================================

atualizar_az() {
    echo ""
    echo "=== Atualizando a Azure CLI ==="

    # Atualiza a CLI para a versão mais recente
    # Funciona tanto para instalações via apt, brew ou pip
    az upgrade --yes

    echo "✓ Azure CLI atualizada!"
}

# =============================================================
# EXECUÇÃO — Chame a função desejada
# =============================================================

# Descomente a função do seu sistema operacional:

# install_ubuntu     # Para Ubuntu/Debian/WSL2
# install_macos      # Para macOS
# install_pip        # Para qualquer sistema com Python

verificar_instalacao
configurar_az
instalar_extensoes

echo ""
echo "========================================="
echo "Instalação e configuração concluídas!"
echo "Próximo passo: execute 02_autenticacao.sh"
echo "========================================="
