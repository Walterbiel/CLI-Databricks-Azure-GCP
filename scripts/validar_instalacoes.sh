#!/bin/bash
# =============================================================
# scripts/validar_instalacoes.sh
# Verifica se todas as CLIs estão instaladas e configuradas
#
# Execute: bash scripts/validar_instalacoes.sh
# =============================================================

echo "============================================="
echo "Validação de Instalações — CLIs para Dados"
echo "$(date '+%Y-%m-%d %H:%M:%S')"
echo "============================================="
echo ""

FALHAS=0
AVISOS=0

verificar_comando() {
    local nome=$1
    local comando=$2
    local versao_cmd=$3

    if command -v $comando &>/dev/null; then
        VERSAO=$($versao_cmd 2>&1 | head -1)
        echo "✓ $nome"
        echo "    $VERSAO"
    else
        echo "✗ $nome — NÃO ENCONTRADO"
        echo "    Instale seguindo: $nome/01_instalacao_configuracao.sh"
        FALHAS=$((FALHAS + 1))
    fi
}

# =============================================================
# AZURE CLI
# =============================================================
echo "--- Azure CLI ---"
verificar_comando "Azure CLI (az)" "az" "az --version"

# Verificar autenticação Azure
if command -v az &>/dev/null; then
    if az account show &>/dev/null; then
        CONTA=$(az account show --query "user.name" --output tsv 2>/dev/null)
        SUBSCRIPTION=$(az account show --query "name" --output tsv 2>/dev/null)
        echo "  Conta:        $CONTA"
        echo "  Subscription: $SUBSCRIPTION"
    else
        echo "  ⚠ Não autenticado — execute: az login"
        AVISOS=$((AVISOS + 1))
    fi
fi

echo ""

# =============================================================
# DATABRICKS CLI
# =============================================================
echo "--- Databricks CLI ---"
verificar_comando "Databricks CLI" "databricks" "databricks --version"

# Verificar configuração Databricks
if command -v databricks &>/dev/null; then
    if [ -f ~/.databrickscfg ]; then
        HOST=$(grep "^host" ~/.databrickscfg | head -1 | awk '{print $3}')
        echo "  Config:  ~/.databrickscfg encontrado"
        echo "  Host:    $HOST"

        # Testar conexão
        if databricks clusters list &>/dev/null; then
            echo "  Status:  ✓ Conexão OK"
        else
            echo "  Status:  ⚠ Falha na conexão (verifique token)"
            AVISOS=$((AVISOS + 1))
        fi
    else
        echo "  ⚠ Não configurado — execute: databricks configure --token"
        AVISOS=$((AVISOS + 1))
    fi
fi

echo ""

# =============================================================
# GOOGLE CLOUD SDK
# =============================================================
echo "--- Google Cloud SDK ---"
verificar_comando "gcloud" "gcloud" "gcloud --version"
verificar_comando "gsutil" "gsutil" "gsutil --version"
verificar_comando "bq (BigQuery)" "bq" "bq --version"

# Verificar autenticação GCP
if command -v gcloud &>/dev/null; then
    CONTA_GCP=$(gcloud auth list --filter=status:ACTIVE --format="value(account)" 2>/dev/null)
    if [ -n "$CONTA_GCP" ]; then
        PROJETO_GCP=$(gcloud config get-value project 2>/dev/null)
        echo "  Conta:   $CONTA_GCP"
        echo "  Projeto: ${PROJETO_GCP:-'(não configurado)'}"
        if [ -z "$PROJETO_GCP" ] || [ "$PROJETO_GCP" = "(unset)" ]; then
            echo "  ⚠ Projeto não configurado — execute: gcloud config set project MEU-PROJETO"
            AVISOS=$((AVISOS + 1))
        fi
    else
        echo "  ⚠ Não autenticado — execute: gcloud auth login"
        AVISOS=$((AVISOS + 1))
    fi
fi

echo ""

# =============================================================
# DEPENDÊNCIAS ADICIONAIS
# =============================================================
echo "--- Dependências adicionais ---"

verificar_comando "Python 3" "python3" "python3 --version"
verificar_comando "pip" "pip3" "pip3 --version"
verificar_comando "curl" "curl" "curl --version"
verificar_comando "git" "git" "git --version"

echo ""

# =============================================================
# RESULTADO FINAL
# =============================================================
echo "============================================="
echo "RESULTADO DA VALIDAÇÃO"
echo "============================================="

if [ $FALHAS -eq 0 ] && [ $AVISOS -eq 0 ]; then
    echo "✓ Tudo instalado e configurado!"
    echo "  Você está pronto para usar os scripts deste guia."
elif [ $FALHAS -eq 0 ] && [ $AVISOS -gt 0 ]; then
    echo "⚠ Ferramentas instaladas, mas $AVISOS autenticação(ões) pendente(s)"
    echo "  Siga as instruções de ⚠ acima para configurar as autenticações."
else
    echo "✗ $FALHAS ferramenta(s) não instalada(s)"
    echo "  $AVISOS autenticação(ões) pendente(s)"
    echo ""
    echo "  Instale as ferramentas faltantes seguindo os scripts"
    echo "  de instalação em cada pasta do projeto."
fi

echo "============================================="
exit $FALHAS
