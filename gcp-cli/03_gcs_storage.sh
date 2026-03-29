#!/bin/bash
# =============================================================
# 03_gcs_storage.sh
# GCP CLI — Google Cloud Storage (GCS)
#
# Objetivo: Criar e gerenciar buckets e objetos no GCS,
#           o armazenamento de objetos do Google Cloud.
#
# Ferramentas usadas:
#   gsutil → Ferramenta clássica e completa para GCS
#   gcloud storage → Nova versão (mais rápida, recomendada)
#
# Conceitos:
#   Bucket: Container de arquivos (nome globalmente único!)
#   Object: Qualquer arquivo dentro do bucket
#   Prefix: "caminho" que simula pastas (gs://bucket/pasta/arquivo)
#   Storage Class: Custo x disponibilidade
#     STANDARD: Acesso frequente (mais caro)
#     NEARLINE:  Acesso mensal (arquivos de análise)
#     COLDLINE:  Acesso trimestral (backup)
#     ARCHIVE:   Acesso anual (arquivamento longo)
# =============================================================

# =============================================================
# VARIÁVEIS
# =============================================================
PROJETO=$(gcloud config get-value project 2>/dev/null)
REGIAO="southamerica-east1"    # São Paulo — menor latência no Brasil

# Nome do bucket — DEVE SER ÚNICO NO MUNDO INTEIRO
# Boas práticas: use o ID do projeto como prefixo
BUCKET_DATALAKE="${PROJETO}-datalake"
BUCKET_TEMP="${PROJETO}-temp-jobs"

echo "=== Google Cloud Storage ==="
echo "Projeto: $PROJETO"
echo "Bucket principal: gs://${BUCKET_DATALAKE}/"

# =============================================================
# PARTE 1 — CRIAR BUCKETS
# =============================================================

echo ""
echo "=== Criando buckets ==="

# -------------------------------------------------------
# Criar bucket principal para o Data Lake
# -p: projeto
# -l: localização (região)
# -c: classe de armazenamento
# -------------------------------------------------------

# Usando gsutil (clássico)
gsutil mb \
  -p $PROJETO \
  -l $REGIAO \
  -c STANDARD \
  gs://${BUCKET_DATALAKE}/ 2>/dev/null && \
  echo "Bucket criado: gs://${BUCKET_DATALAKE}/" || \
  echo "Bucket já existe ou erro. Continuando..."

# Usando gcloud storage (nova CLI — mais rápida)
# gcloud storage buckets create gs://${BUCKET_DATALAKE} \
#   --project=$PROJETO \
#   --location=$REGIAO \
#   --default-storage-class=STANDARD

# -------------------------------------------------------
# Criar bucket para jobs temporários (Dataflow, Dataproc)
# -------------------------------------------------------
gsutil mb \
  -p $PROJETO \
  -l $REGIAO \
  gs://${BUCKET_TEMP}/ 2>/dev/null || echo "Bucket temp já existe."

# -------------------------------------------------------
# Listar todos os buckets do projeto
# -------------------------------------------------------
echo ""
echo "Buckets no projeto $PROJETO:"
gsutil ls -p $PROJETO 2>/dev/null || gcloud storage buckets list --project=$PROJETO

# =============================================================
# PARTE 2 — CRIAR ESTRUTURA DO DATA LAKE
# =============================================================

echo ""
echo "=== Criando estrutura de pastas no Data Lake ==="

# -------------------------------------------------------
# No GCS não existem pastas reais — simulamos criando
# um arquivo placeholder (.keep) em cada "pasta"
# -------------------------------------------------------

# Estrutura Medallion Architecture
CAMADAS=("landing/" "raw/" "trusted/" "refined/" "curated/")

for camada in "${CAMADAS[@]}"; do
    # Cria um arquivo placeholder para simular a "pasta"
    echo "criado em $(date)" | gsutil cp - gs://${BUCKET_DATALAKE}/${camada}.keep 2>/dev/null
    echo "Pasta criada: gs://${BUCKET_DATALAKE}/${camada}"
done

echo "Estrutura do Data Lake criada!"

# =============================================================
# PARTE 3 — UPLOAD DE ARQUIVOS
# =============================================================

echo ""
echo "=== Upload de arquivos ==="

# Criar arquivo CSV de exemplo para upload
cat > /tmp/vendas_2024.csv << 'EOF'
id,data,produto,quantidade,valor,regiao
1,2024-01-15,Produto A,10,1500.00,Sul
2,2024-01-15,Produto B,5,449.50,Sudeste
3,2024-01-16,Produto C,20,900.00,Norte
4,2024-01-16,Produto A,3,450.00,Centro-Oeste
5,2024-01-17,Produto D,8,1760.00,Nordeste
EOF

# -------------------------------------------------------
# Upload de um arquivo simples
# -------------------------------------------------------
gsutil cp /tmp/vendas_2024.csv \
  gs://${BUCKET_DATALAKE}/raw/vendas/2024/01/vendas_2024.csv
echo "Arquivo enviado: gs://${BUCKET_DATALAKE}/raw/vendas/2024/01/vendas_2024.csv"

# -------------------------------------------------------
# Upload com múltiplos arquivos em paralelo (-m = multi-thread)
# O -m é ESSENCIAL para uploads grandes — muito mais rápido!
# -------------------------------------------------------
# gsutil -m cp ./dados/*.csv gs://${BUCKET_DATALAKE}/landing/

# -------------------------------------------------------
# Upload recursivo de pasta inteira
# -------------------------------------------------------
# gsutil -m cp -r ./dados/vendas/ gs://${BUCKET_DATALAKE}/raw/vendas/

# -------------------------------------------------------
# Upload preservando metadados e estrutura de pastas
# -------------------------------------------------------
# gsutil -m rsync -r ./dados/ gs://${BUCKET_DATALAKE}/raw/

# =============================================================
# PARTE 4 — LISTAR E NAVEGAR
# =============================================================

echo ""
echo "=== Listando objetos ==="

# Listar raiz do bucket
gsutil ls gs://${BUCKET_DATALAKE}/ 2>/dev/null

# Listar com detalhes (tamanho, data)
# gsutil ls -l gs://${BUCKET_DATALAKE}/raw/

# Listar recursivamente
# gsutil ls -r gs://${BUCKET_DATALAKE}/raw/vendas/

# Listar com tamanho human-readable
# gsutil ls -lh gs://${BUCKET_DATALAKE}/raw/vendas/ | sort -k2

# Buscar arquivos por padrão (wildcards)
# gsutil ls gs://${BUCKET_DATALAKE}/raw/vendas/2024/**/*.csv
# gsutil ls gs://${BUCKET_DATALAKE}/raw/vendas/2024/*/vendas_*.csv

# =============================================================
# PARTE 5 — DOWNLOAD DE ARQUIVOS
# =============================================================

echo ""
echo "=== Download de arquivos ==="

# Download de um arquivo
gsutil cp gs://${BUCKET_DATALAKE}/raw/vendas/2024/01/vendas_2024.csv \
  /tmp/vendas_baixado.csv 2>/dev/null && \
  echo "Arquivo baixado: /tmp/vendas_baixado.csv"

# Download de múltiplos arquivos em paralelo
# gsutil -m cp gs://${BUCKET_DATALAKE}/raw/vendas/2024/*.csv ./downloads/

# Download recursivo de pasta
# gsutil -m cp -r gs://${BUCKET_DATALAKE}/raw/vendas/ ./dados-locais/

# =============================================================
# PARTE 6 — COPIAR, MOVER E DELETAR
# =============================================================

echo ""
echo "=== Operações de cópia e movimentação ==="

# -------------------------------------------------------
# Copiar objeto para outra pasta no mesmo bucket
# Operação server-side — rápida e sem custo de rede
# -------------------------------------------------------
# gsutil cp \
#   gs://${BUCKET_DATALAKE}/raw/vendas/2024/01/vendas_2024.csv \
#   gs://${BUCKET_DATALAKE}/trusted/vendas/2024/01/vendas_2024.csv

# -------------------------------------------------------
# Mover arquivo (copia + deleta o original)
# -------------------------------------------------------
# gsutil mv \
#   gs://${BUCKET_DATALAKE}/landing/arquivo.csv \
#   gs://${BUCKET_DATALAKE}/raw/arquivo.csv

# -------------------------------------------------------
# Sincronizar pasta local com bucket (como rsync)
# Só envia arquivos novos ou modificados — eficiente!
# -r: recursivo | -d: deleta remotos que não existem mais localmente
# -------------------------------------------------------
# gsutil -m rsync -r ./dados/ gs://${BUCKET_DATALAKE}/raw/

# -------------------------------------------------------
# Deletar um objeto
# -------------------------------------------------------
# gsutil rm gs://${BUCKET_DATALAKE}/raw/arquivo_antigo.csv

# Deletar pasta inteira (recursivo)
# gsutil -m rm -r gs://${BUCKET_DATALAKE}/raw/dados_temp/

# =============================================================
# PARTE 7 — CONFIGURAÇÕES DO BUCKET
# =============================================================

echo ""
echo "=== Configurações do bucket ==="

# -------------------------------------------------------
# Configurar ciclo de vida automático
# Exemplo: mover para Coldline após 90 dias, deletar após 365 dias
# -------------------------------------------------------
cat > /tmp/lifecycle.json << 'EOF'
{
  "lifecycle": {
    "rule": [
      {
        "action": {
          "type": "SetStorageClass",
          "storageClass": "NEARLINE"
        },
        "condition": {
          "age": 30,
          "matchesStorageClass": ["STANDARD"]
        }
      },
      {
        "action": {
          "type": "SetStorageClass",
          "storageClass": "COLDLINE"
        },
        "condition": {
          "age": 90,
          "matchesStorageClass": ["NEARLINE"]
        }
      },
      {
        "action": {
          "type": "Delete"
        },
        "condition": {
          "age": 365
        }
      }
    ]
  }
}
EOF

# Aplicar política de ciclo de vida
# gsutil lifecycle set /tmp/lifecycle.json gs://${BUCKET_DATALAKE}/
# echo "Política de ciclo de vida configurada"

# Ver política atual
# gsutil lifecycle get gs://${BUCKET_DATALAKE}/

# -------------------------------------------------------
# Ver informações gerais do bucket
# -------------------------------------------------------
gsutil ls -L -b gs://${BUCKET_DATALAKE}/ 2>/dev/null | head -20

echo ""
echo "========================================="
echo "Script de GCS concluído!"
echo "Próximo passo: execute 04_bigquery.sh"
echo "========================================="
