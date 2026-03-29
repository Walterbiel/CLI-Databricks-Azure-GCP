#!/bin/bash
# =============================================================
# 01_instalacao_configuracao.sh
# GCP CLI — Instalação e Configuração do Google Cloud SDK
#
# Objetivo: Instalar o Google Cloud SDK (gcloud, gsutil, bq)
#           e configurar o ambiente para uso com dados.
#
# O SDK inclui:
#   gcloud  → Gerenciamento geral de recursos GCP
#   gsutil  → Google Cloud Storage (arquivos/buckets)
#   bq      → BigQuery (queries e carregamento de dados)
# =============================================================

# =============================================================
# PARTE 1 — INSTALAÇÃO
# =============================================================

instalar_ubuntu() {
    echo "=== Instalando Google Cloud SDK no Ubuntu/Debian ==="

    # Adicionar a chave GPG do repositório do Google
    curl https://packages.cloud.google.com/apt/doc/apt-key.gpg | \
      sudo gpg --dearmor -o /usr/share/keyrings/cloud.google.gpg

    # Adicionar o repositório do Cloud SDK
    echo "deb [signed-by=/usr/share/keyrings/cloud.google.gpg] https://packages.cloud.google.com/apt cloud-sdk main" | \
      sudo tee -a /etc/apt/sources.list.d/google-cloud-sdk.list

    # Atualizar e instalar
    sudo apt-get update
    sudo apt-get install -y google-cloud-cli

    echo "✓ Google Cloud SDK instalado!"
}

instalar_script_oficial() {
    echo "=== Instalando via script oficial (qualquer Linux/macOS) ==="

    # Baixa e executa o script interativo de instalação
    # O script pergunta onde instalar e configura o PATH automaticamente
    curl https://sdk.cloud.google.com | bash

    # Recarregar o shell para aplicar o PATH
    exec -l $SHELL

    echo "✓ Google Cloud SDK instalado!"
}

instalar_macos() {
    echo "=== Instalando no macOS via Homebrew ==="

    if ! command -v brew &>/dev/null; then
        echo "Homebrew não encontrado: https://brew.sh"
        exit 1
    fi

    # --cask instala aplicativos macOS
    brew install --cask google-cloud-sdk

    # Adicionar ao PATH (zsh — padrão no macOS moderno)
    echo 'source "$(brew --prefix)/share/google-cloud-sdk/path.zsh.inc"' >> ~/.zshrc
    echo 'source "$(brew --prefix)/share/google-cloud-sdk/completion.zsh.inc"' >> ~/.zshrc

    source ~/.zshrc
    echo "✓ Google Cloud SDK instalado!"
}

# =============================================================
# PARTE 2 — VERIFICAR INSTALAÇÃO
# =============================================================

verificar() {
    echo ""
    echo "=== Verificando instalação ==="

    # Verificar gcloud
    if command -v gcloud &>/dev/null; then
        echo "✓ gcloud encontrado: $(gcloud --version | head -1)"
    else
        echo "✗ gcloud não encontrado"
    fi

    # Verificar gsutil
    if command -v gsutil &>/dev/null; then
        echo "✓ gsutil encontrado: $(gsutil --version 2>&1 | head -1)"
    else
        echo "✗ gsutil não encontrado"
        echo "  O gsutil pode estar incluído no SDK como: gcloud storage"
    fi

    # Verificar bq
    if command -v bq &>/dev/null; then
        echo "✓ bq encontrado: $(bq --version 2>&1)"
    else
        echo "✗ bq não encontrado"
    fi
}

# =============================================================
# PARTE 3 — CONFIGURAR PROPRIEDADES PADRÃO
# =============================================================

configurar() {
    echo ""
    echo "=== Configurando Google Cloud SDK ==="

    # -------------------------------------------------------
    # Definir projeto padrão
    # O ID do projeto está no console do GCP:
    # console.cloud.google.com → selecionar projeto → copiar ID
    # ATENÇÃO: o ID do projeto (ex: meu-projeto-123) é diferente
    #          do NOME do projeto (ex: Meu Projeto)
    # -------------------------------------------------------
    # gcloud config set project MEU-PROJETO-ID

    # -------------------------------------------------------
    # Definir região padrão
    # Para dados no Brasil:
    #   southamerica-east1  → São Paulo (mais comum)
    #   southamerica-west1  → Santiago (alternativa)
    # -------------------------------------------------------
    # gcloud config set compute/region southamerica-east1

    # -------------------------------------------------------
    # Definir zona padrão (sub-região)
    # Exemplos para southamerica-east1:
    #   southamerica-east1-a
    #   southamerica-east1-b
    #   southamerica-east1-c
    # -------------------------------------------------------
    # gcloud config set compute/zone southamerica-east1-a

    # -------------------------------------------------------
    # Definir formato de saída padrão
    # Opções: json (default), yaml, table, value, flattened
    # -------------------------------------------------------
    # gcloud config set core/format yaml

    # Ver toda a configuração atual
    echo "Configuração atual do SDK:"
    gcloud config list 2>/dev/null || echo "Execute 'gcloud auth login' primeiro."
}

# =============================================================
# PARTE 4 — GERENCIAR CONFIGURAÇÕES (PROFILES)
# =============================================================

configurar_profiles() {
    echo ""
    echo "=== Gerenciando configurações (gcloud configurations) ==="

    # -------------------------------------------------------
    # O gcloud suporta múltiplas "configurations" (como profiles)
    # Útil para trabalhar com múltiplos projetos/ambientes
    # -------------------------------------------------------

    # Criar configuração para desenvolvimento
    gcloud config configurations create dev 2>/dev/null || true
    gcloud config set project MEU-PROJETO-DEV --configuration=dev
    gcloud config set compute/region southamerica-east1 --configuration=dev

    # Criar configuração para produção
    gcloud config configurations create producao 2>/dev/null || true
    gcloud config set project MEU-PROJETO-PROD --configuration=producao
    gcloud config set compute/region southamerica-east1 --configuration=producao

    # Listar configurações disponíveis
    echo "Configurações disponíveis:"
    gcloud config configurations list

    # Ativar uma configuração
    # gcloud config configurations activate dev
    # gcloud config configurations activate producao

    # OU usar --configuration em cada comando:
    # gcloud storage ls --configuration=producao
}

# =============================================================
# PARTE 5 — INSTALAR COMPONENTES ADICIONAIS
# =============================================================

instalar_componentes() {
    echo ""
    echo "=== Instalando componentes adicionais ==="

    # -------------------------------------------------------
    # O SDK tem componentes opcionais que podem ser instalados
    # conforme a necessidade
    # -------------------------------------------------------

    # Ver componentes disponíveis
    gcloud components list 2>/dev/null

    # Instalar componente para BigQuery Storage API (mais performance)
    # gcloud components install bq

    # Instalar kubectl (se precisar de GKE — Kubernetes)
    # gcloud components install kubectl

    # Instalar componente de emuladores (para desenvolvimento local)
    # gcloud components install cloud-datastore-emulator
    # gcloud components install bigtable

    # Atualizar todos os componentes instalados
    gcloud components update --quiet 2>/dev/null || true

    echo "✓ Componentes verificados"
}

# =============================================================
# PARTE 6 — HABILITAR APIs NECESSÁRIAS
# =============================================================

habilitar_apis() {
    echo ""
    echo "=== Habilitando APIs do GCP para dados ==="

    # -------------------------------------------------------
    # Todas as APIs do GCP precisam ser habilitadas no projeto
    # antes de usar. Por padrão, muitas estão desabilitadas.
    # -------------------------------------------------------

    # Verificar se está autenticado e com projeto definido
    PROJETO=$(gcloud config get-value project 2>/dev/null)
    if [ -z "$PROJETO" ] || [ "$PROJETO" = "(unset)" ]; then
        echo "Defina o projeto primeiro: gcloud config set project MEU-PROJETO"
        return
    fi

    echo "Habilitando APIs no projeto: $PROJETO"

    # APIs essenciais para dados
    gcloud services enable storage.googleapis.com \
      bigquery.googleapis.com \
      dataflow.googleapis.com \
      dataproc.googleapis.com \
      cloudfunctions.googleapis.com \
      cloudscheduler.googleapis.com \
      --project $PROJETO 2>/dev/null && \
      echo "✓ APIs habilitadas!" || \
      echo "Faça login primeiro: gcloud auth login"
}

# =============================================================
# EXECUÇÃO
# =============================================================

# Escolha o método de instalação para seu sistema:
# instalar_ubuntu        # Ubuntu/Debian
# instalar_script_oficial # Qualquer Linux/macOS
# instalar_macos         # macOS com Homebrew

verificar
configurar
# habilitar_apis   # Descomente após autenticação

echo ""
echo "========================================="
echo "Instalação concluída!"
echo "Próximo passo: execute 02_autenticacao.sh"
echo "========================================="
