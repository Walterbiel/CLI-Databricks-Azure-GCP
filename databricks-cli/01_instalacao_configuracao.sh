#!/bin/bash
# =============================================================
# 01_instalacao_configuracao.sh
# Databricks CLI — Instalação e Configuração Inicial
#
# Objetivo: Instalar a Databricks CLI e configurar o ambiente
#           para interagir com workspaces Databricks.
#
# Existem duas versões da CLI:
#   - Versão legada (v0.18): pip install databricks-cli
#   - Versão nova (v0.200+): binário Go, mais rápida e moderna
# =============================================================

# =============================================================
# PARTE 1 — INSTALAÇÃO DA CLI LEGADA (pip)
# Mais compatível — funciona bem para a maioria dos casos
# =============================================================

instalar_legada() {
    echo "=== Instalando Databricks CLI (versão legada via pip) ==="

    # Verifica se o Python está instalado
    if ! command -v python3 &> /dev/null; then
        echo "ERRO: Python3 não encontrado. Instale o Python 3.8+."
        exit 1
    fi

    # Verifica se o pip está disponível
    if ! command -v pip3 &> /dev/null; then
        echo "ERRO: pip3 não encontrado."
        exit 1
    fi

    # Instala a Databricks CLI
    # A versão legada usa 'databricks-cli' no pip
    pip3 install databricks-cli

    # Verifica se foi instalado corretamente
    if command -v databricks &> /dev/null; then
        echo "✓ Databricks CLI instalada!"
        databricks --version
    else
        echo "✗ Instalação falhou ou 'databricks' não está no PATH."
        echo "  Tente: pip3 install --user databricks-cli"
        echo "  E adicione ~/.local/bin ao PATH."
    fi
}

# =============================================================
# PARTE 2 — INSTALAÇÃO DA CLI NOVA (Go-based, v0.200+)
# Mais rápida e com suporte a DABs (Databricks Asset Bundles)
# =============================================================

instalar_nova_linux() {
    echo "=== Instalando Databricks CLI nova versão (Linux/macOS) ==="

    # Baixa e executa o script oficial de instalação
    # Este script detecta o SO e baixa o binário correto
    curl -fsSL https://raw.githubusercontent.com/databricks/setup-cli/main/install.sh | sh

    # Verificar instalação
    if command -v databricks &> /dev/null; then
        echo "✓ Databricks CLI (nova) instalada!"
        databricks version
    fi
}

instalar_nova_macos() {
    echo "=== Instalando Databricks CLI nova versão (macOS via Homebrew) ==="

    if ! command -v brew &> /dev/null; then
        echo "Homebrew não encontrado. Use o método Linux ou instale o Homebrew."
        exit 1
    fi

    brew tap databricks/tap
    brew install databricks
    databricks version
}

# =============================================================
# PARTE 3 — VERIFICAR INSTALAÇÃO
# =============================================================

verificar() {
    echo ""
    echo "=== Verificando instalação ==="

    if command -v databricks &> /dev/null; then
        echo "✓ databricks encontrado no PATH"
        databricks --version 2>/dev/null || databricks version 2>/dev/null
    else
        echo "✗ databricks não encontrado"
        echo "  Possíveis soluções:"
        echo "  1. pip3 install databricks-cli"
        echo "  2. Adicionar ~/.local/bin ao PATH:"
        echo "     export PATH=\$HOME/.local/bin:\$PATH"
        exit 1
    fi
}

# =============================================================
# PARTE 4 — CONFIGURAÇÃO DO AMBIENTE
# =============================================================

configurar_ambiente() {
    echo ""
    echo "=== Configurando ambiente ==="

    # -------------------------------------------------------
    # Adicionar ao PATH permanentemente (bash)
    # Necessário quando instalado com pip --user
    # -------------------------------------------------------
    if ! grep -q "\.local/bin" ~/.bashrc 2>/dev/null; then
        echo 'export PATH=$HOME/.local/bin:$PATH' >> ~/.bashrc
        echo "PATH configurado no .bashrc"
    fi

    # Para zsh (macOS padrão)
    if ! grep -q "\.local/bin" ~/.zshrc 2>/dev/null; then
        echo 'export PATH=$HOME/.local/bin:$PATH' >> ~/.zshrc
        echo "PATH configurado no .zshrc"
    fi

    # Recarregar o PATH na sessão atual
    export PATH=$HOME/.local/bin:$PATH

    echo "✓ Ambiente configurado"
}

# =============================================================
# PARTE 5 — ESTRUTURA DO ARQUIVO DE CONFIGURAÇÃO
# =============================================================

mostrar_estrutura_config() {
    echo ""
    echo "=== Estrutura do arquivo de configuração (~/.databrickscfg) ==="

    # O arquivo .databrickscfg armazena os perfis de conexão
    # Cada [seção] é um perfil diferente (workspace diferente)

    cat << 'EOF'
# Exemplo do arquivo ~/.databrickscfg
# Este arquivo é criado automaticamente pelo comando:
# databricks configure --token

[DEFAULT]
host = https://adb-1234567890.azuredatabricks.net
token = dapi_abcdef1234567890abcdef1234567890

[producao]
host = https://adb-PRODUCAO.azuredatabricks.net
token = dapi_TOKEN_DE_PRODUCAO

[homologacao]
host = https://adb-HOMOLOGACAO.azuredatabricks.net
token = dapi_TOKEN_DE_HOMOLOGACAO

[dev]
host = https://adb-DEV.azuredatabricks.net
token = dapi_TOKEN_DE_DEV
EOF

    echo ""
    echo "Para usar um perfil específico:"
    echo "  databricks clusters list --profile producao"
    echo "  databricks jobs list --profile dev"
}

# =============================================================
# EXECUÇÃO
# =============================================================

instalar_legada     # Instala via pip (versão legada)
# instalar_nova_linux  # Descomente para instalar versão nova no Linux/macOS

verificar
configurar_ambiente
mostrar_estrutura_config

echo ""
echo "========================================="
echo "Instalação concluída!"
echo "Próximo passo: execute 02_autenticacao.sh"
echo "========================================="
