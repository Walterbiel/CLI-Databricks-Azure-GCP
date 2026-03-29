#!/bin/bash
# =============================================================
# 05_dbfs.sh
# Databricks CLI — DBFS (Databricks File System)
#
# Objetivo: Gerenciar arquivos no DBFS via CLI.
#
# O que é o DBFS?
#   DBFS é um sistema de arquivos distribuído do Databricks.
#   Funciona como uma "camada de abstração" sobre o armazenamento
#   real (Azure Blob Storage, S3, GCS, etc.).
#
# Estrutura do DBFS:
#   dbfs:/                     → Raiz do sistema de arquivos
#   dbfs:/FileStore/           → Arquivos de usuário (UI, downloads)
#   dbfs:/FileStore/shared/    → Compartilhado entre usuários
#   dbfs:/mnt/                 → Montagens de Data Lakes externos
#   dbfs:/databricks/          → Arquivos internos do sistema
#   dbfs:/user/hive/warehouse/ → Tabelas Delta/Hive
# =============================================================

PERFIL=""

echo "=== Databricks CLI — DBFS ==="

# =============================================================
# PARTE 1 — NAVEGAÇÃO NO DBFS
# =============================================================

echo ""
echo "=== Navegando no DBFS ==="

# Listar conteúdo da raiz do DBFS
databricks fs ls dbfs:/ $PERFIL 2>/dev/null || echo "Configure a autenticação primeiro."

# Listar conteúdo de uma pasta específica
# databricks fs ls dbfs:/FileStore/ $PERFIL

# Listar com detalhes (tamanho, tipo)
# databricks fs ls --long dbfs:/FileStore/ $PERFIL

# Listar recursivamente
# databricks fs ls --recursive dbfs:/FileStore/dados/ $PERFIL

# =============================================================
# PARTE 2 — CRIAR DIRETÓRIOS
# =============================================================

echo ""
echo "=== Criando estrutura de diretórios ==="

# Criar diretórios para organizar scripts e dados
databricks fs mkdirs dbfs:/FileStore/scripts/ $PERFIL 2>/dev/null
databricks fs mkdirs dbfs:/FileStore/scripts/etl/ $PERFIL 2>/dev/null
databricks fs mkdirs dbfs:/FileStore/dados/entrada/ $PERFIL 2>/dev/null
databricks fs mkdirs dbfs:/FileStore/dados/saida/ $PERFIL 2>/dev/null
databricks fs mkdirs dbfs:/FileStore/libs/ $PERFIL 2>/dev/null

echo "Diretórios criados"

# =============================================================
# PARTE 3 — UPLOAD DE ARQUIVOS
# =============================================================

echo ""
echo "=== Upload de arquivos ==="

# -------------------------------------------------------
# Upload de um arquivo local para o DBFS
# A sintaxe é: databricks fs cp [origem] [destino]
# -------------------------------------------------------

# Criar arquivo de exemplo para upload
cat > /tmp/processar_dados.py << 'PYEOF'
# processar_dados.py
# Script PySpark para processar dados de vendas

from pyspark.sql import SparkSession
from pyspark.sql.functions import col, sum as spark_sum, avg, count

# Inicializa a SparkSession (já existe no Databricks)
spark = SparkSession.builder.getOrCreate()

# Lê os dados da tabela Delta
df = spark.read.format("delta").load("dbfs:/dados/entrada/vendas/")

# Transformações
resultado = df.groupBy("produto", "regiao").agg(
    spark_sum("valor").alias("total_vendas"),
    avg("valor").alias("ticket_medio"),
    count("*").alias("qtd_vendas")
)

# Salva o resultado
resultado.write.format("delta").mode("overwrite").save("dbfs:/dados/saida/vendas_agregadas/")

print("Processamento concluído!")
PYEOF

# Upload do script Python para o DBFS
databricks fs cp /tmp/processar_dados.py dbfs:/FileStore/scripts/etl/processar_dados.py $PERFIL 2>/dev/null
echo "Script Python enviado para o DBFS"

# -------------------------------------------------------
# Upload com sobrescrita forçada
# -------------------------------------------------------
# databricks fs cp --overwrite /tmp/script.py dbfs:/FileStore/scripts/script.py $PERFIL

# -------------------------------------------------------
# Upload recursivo (pasta inteira)
# -------------------------------------------------------
# databricks fs cp --recursive ./scripts/ dbfs:/FileStore/scripts/ $PERFIL

# =============================================================
# PARTE 4 — DOWNLOAD DE ARQUIVOS
# =============================================================

echo ""
echo "=== Download de arquivos ==="

# Download de arquivo do DBFS para local
# databricks fs cp dbfs:/FileStore/scripts/etl/processar_dados.py ./downloads/ $PERFIL

# Download recursivo (pasta inteira)
# databricks fs cp --recursive dbfs:/FileStore/scripts/ ./scripts_backup/ $PERFIL

# =============================================================
# PARTE 5 — MOVER E COPIAR ARQUIVOS
# =============================================================

echo ""
echo "=== Movendo e copiando arquivos ==="

# Copiar arquivo dentro do DBFS
# databricks fs cp dbfs:/FileStore/scripts/etl/processar_dados.py \
#                  dbfs:/FileStore/scripts/etl/processar_dados_backup.py $PERFIL

# Mover arquivo dentro do DBFS
# Não existe 'move' nativo — é cp + rm
# databricks fs cp dbfs:/FileStore/scripts/arquivo.py dbfs:/FileStore/scripts/pasta/arquivo.py $PERFIL
# databricks fs rm dbfs:/FileStore/scripts/arquivo.py $PERFIL

# =============================================================
# PARTE 6 — DELETAR ARQUIVOS E DIRETÓRIOS
# =============================================================

echo ""
echo "=== Deletando arquivos ==="

# Deletar um arquivo específico
# databricks fs rm dbfs:/FileStore/dados/arquivo_temp.csv $PERFIL

# Deletar pasta e todo seu conteúdo (recursivo)
# ATENÇÃO: Esta operação é IRREVERSÍVEL!
# databricks fs rm --recursive dbfs:/FileStore/dados/temporarios/ $PERFIL

# =============================================================
# PARTE 7 — MONTAGEM DE DATA LAKES EXTERNOS (dbfs:/mnt/)
# =============================================================

echo ""
echo "=== Montagem de Data Lakes externos ==="

# -------------------------------------------------------
# Montar Azure Data Lake Storage Gen2 no DBFS
# Isso permite acessar o ADLS como se fosse um diretório local
# no Databricks: dbfs:/mnt/meu-datalake/
#
# IMPORTANTE: Execute este código em um NOTEBOOK Databricks,
# não na CLI. A CLI não executa código Spark diretamente.
# -------------------------------------------------------

cat << 'MONTAGEM'
# Código para executar em um NOTEBOOK Databricks (não na CLI)
# Cole este código em uma célula do notebook e execute:

# Configurações do ADLS Gen2
configs = {
    "fs.azure.account.auth.type": "OAuth",
    "fs.azure.account.oauth.provider.type": "org.apache.hadoop.fs.azurebfs.oauth2.ClientCredsTokenProvider",
    "fs.azure.account.oauth2.client.id": dbutils.secrets.get(scope="azure", key="client-id"),
    "fs.azure.account.oauth2.client.secret": dbutils.secrets.get(scope="azure", key="client-secret"),
    "fs.azure.account.oauth2.client.endpoint": f"https://login.microsoftonline.com/{dbutils.secrets.get(scope='azure', key='tenant-id')}/oauth2/token"
}

# Montar o container 'raw' do ADLS
dbutils.fs.mount(
    source="abfss://raw@meudatalake.dfs.core.windows.net/",
    mount_point="/mnt/datalake/raw",
    extra_configs=configs
)

# Verificar a montagem
display(dbutils.fs.ls("/mnt/datalake/raw"))

# Listar montagens existentes
display(dbutils.fs.mounts())

# Desmontar quando não precisar mais
# dbutils.fs.unmount("/mnt/datalake/raw")
MONTAGEM

# =============================================================
# PARTE 8 — VERIFICAR TAMANHO E INFORMAÇÕES
# =============================================================

echo ""
echo "=== Informações do DBFS ==="

# Ver detalhes de um arquivo específico
# databricks fs ls --long dbfs:/FileStore/scripts/etl/processar_dados.py $PERFIL

# Listar recursivamente com tamanho de arquivos
# databricks fs ls --long --recursive dbfs:/FileStore/ $PERFIL | head -20

echo ""
echo "========================================="
echo "Script de DBFS concluído!"
echo "Próximo passo: execute 06_secrets.sh"
echo "========================================="
