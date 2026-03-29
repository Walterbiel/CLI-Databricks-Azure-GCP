# Databricks CLI — Guia Completo para Dados

> Referência prática da Databricks CLI focada em clusters, jobs, DBFS, secrets e automação de pipelines Spark.

---

## Sumário

- [O que é a Databricks CLI](#o-que-é-a-databricks-cli)
- [Instalação](#instalação)
- [Autenticação e Configuração](#autenticação-e-configuração)
- [Conceitos Fundamentais do Databricks](#conceitos-fundamentais-do-databricks)
- [Clusters — Criação e Gestão](#clusters--criação-e-gestão)
- [Jobs — Automação de Workloads](#jobs--automação-de-workloads)
- [DBFS — Databricks File System](#dbfs--databricks-file-system)
- [Secrets — Gerenciamento de Segredos](#secrets--gerenciamento-de-segredos)
- [Repos — Git no Databricks](#repos--git-no-databricks)
- [Dicas e Boas Práticas](#dicas-e-boas-práticas)
- [Referências](#referências)

---

## O que é a Databricks CLI

A **Databricks CLI** é a ferramenta de linha de comando oficial para interagir com workspaces Databricks sem precisar acessar a interface web.

**Duas versões existem:**

| Versão | Instalação | Observação |
|---|---|---|
| CLI Legada (v0.18) | `pip install databricks-cli` | Python, mais usada ainda |
| CLI Nova (v0.200+) | Download binário Go | Mais rápida, nova arquitetura |

Este guia cobre **ambas as versões**, indicando quando aplicável.

**Para que serve no dia a dia de dados?**

```
✓ Subir e parar clusters sem abrir o navegador
✓ Disparar jobs de ETL em pipelines CI/CD
✓ Fazer upload de scripts e notebooks via terminal
✓ Gerenciar segredos (tokens, senhas) de forma segura
✓ Sincronizar código Git com o workspace
✓ Automatizar deploys de pipelines Delta Live Tables
```

**Estrutura de um comando Databricks CLI:**
```
databricks  [grupo]  [subcomando]  --parametro valor
     |          |         |
     |          |         └── Ação (create, list, get, delete...)
     |          └── Recurso (clusters, jobs, fs, secrets, repos...)
     └── Programa principal
```

---

## Instalação

Consulte o script completo: [01_instalacao_configuracao.sh](01_instalacao_configuracao.sh)

```bash
# Instalar via pip (versão legada — mais compatível)
pip install databricks-cli

# Verificar instalação
databricks --version

# Instalar versão nova (Go-based — mais rápida)
# Linux/macOS:
curl -fsSL https://raw.githubusercontent.com/databricks/setup-cli/main/install.sh | sh

# Verificar versão nova
databricks version
```

---

## Autenticação e Configuração

Consulte o script completo: [02_autenticacao.sh](02_autenticacao.sh)

**Você precisa de:**
1. A URL do seu workspace: `https://adb-XXXXXXX.azuredatabricks.net`
2. Um Personal Access Token (PAT): gerado no portal Databricks

```bash
# Configurar interativamente (recomendado para início)
databricks configure --token
# Você será solicitado a informar:
#   Databricks Host: https://adb-XXXXXXX.azuredatabricks.net
#   Token: dapi_XXXXXXXXXXXXXXXX

# Verificar configuração
cat ~/.databrickscfg

# Usar múltiplos workspaces com perfis
databricks configure --token --profile producao
databricks configure --token --profile homologacao

# Usar um perfil específico
databricks clusters list --profile producao
```

---

## Conceitos Fundamentais do Databricks

```
Workspace (Ambiente de trabalho)
├── Clusters (Computação)
│   ├── All-Purpose Cluster: Para notebooks interativos
│   └── Job Cluster: Criado e destruído por jobs (mais barato)
│
├── Jobs (Automação)
│   ├── Notebook Task: Executa um notebook
│   ├── Spark Submit Task: Executa um JAR ou Python direto
│   └── DLT Pipeline: Delta Live Tables
│
├── DBFS (Databricks File System)
│   ├── dbfs:/FileStore/: Arquivos do workspace
│   ├── dbfs:/mnt/: Montagens de Data Lakes externos
│   └── dbfs:/databricks/: Arquivos internos do sistema
│
├── Secrets (Segredos)
│   └── Scope > Key = Value (criptografado)
│
└── Repos (Git)
    └── Integração com GitHub, GitLab, Bitbucket, Azure DevOps
```

---

## Clusters — Criação e Gestão

Consulte o script completo: [03_clusters.sh](03_clusters.sh)

```bash
# Listar clusters ativos
databricks clusters list --output JSON

# Criar cluster (via JSON)
databricks clusters create --json '{
  "cluster_name": "meu-cluster-dados",
  "spark_version": "13.3.x-scala2.12",
  "node_type_id": "Standard_DS3_v2",
  "num_workers": 2,
  "autotermination_minutes": 30
}'

# Iniciar cluster
databricks clusters start --cluster-id XXXXXXXX

# Parar cluster
databricks clusters delete --cluster-id XXXXXXXX

# Ver status de um cluster
databricks clusters get --cluster-id XXXXXXXX
```

---

## Jobs — Automação de Workloads

Consulte o script completo: [04_jobs.sh](04_jobs.sh)

```bash
# Listar todos os jobs
databricks jobs list --output JSON

# Executar um job
databricks jobs run-now --job-id 123

# Ver status de uma execução
databricks runs get --run-id 456

# Cancelar execução
databricks runs cancel --run-id 456
```

---

## DBFS — Databricks File System

Consulte o script completo: [05_dbfs.sh](05_dbfs.sh)

```bash
# Listar arquivos
databricks fs ls dbfs:/FileStore/

# Upload de arquivo
databricks fs cp dados.csv dbfs:/FileStore/dados/

# Download de arquivo
databricks fs cp dbfs:/FileStore/dados/resultado.csv ./local/

# Criar diretório
databricks fs mkdirs dbfs:/FileStore/meus-scripts/

# Deletar arquivo
databricks fs rm dbfs:/FileStore/dados/arquivo_antigo.csv
```

---

## Secrets — Gerenciamento de Segredos

Consulte o script completo: [06_secrets.sh](06_secrets.sh)

```bash
# Criar scope de segredos
databricks secrets create-scope --scope meu-projeto

# Adicionar segredo
databricks secrets put --scope meu-projeto --key db-password

# Listar segredos (apenas os nomes — os valores nunca são exibidos)
databricks secrets list --scope meu-projeto

# Usar segredo em notebook Python:
# password = dbutils.secrets.get(scope="meu-projeto", key="db-password")
```

---

## Repos — Git no Databricks

Consulte o script completo: [07_repos.sh](07_repos.sh)

```bash
# Listar repos
databricks repos list

# Criar repo (clonar do Git)
databricks repos create \
  --url https://github.com/meu-usuario/meu-repo \
  --provider gitHub

# Atualizar repo (git pull)
databricks repos update \
  --repo-id 12345 \
  --branch main
```

---

## Dicas e Boas Práticas

```bash
# 1. Sempre use job clusters para execuções automáticas
# Job clusters são criados e destruídos por cada job — muito mais barato
# que manter um all-purpose cluster sempre ligado

# 2. Configure autotermination nos clusters interativos
# Evita esquecer o cluster ligado e acumular custos
# "autotermination_minutes": 30

# 3. Use secrets para TODAS as credenciais
# Nunca coloque senhas, tokens ou chaves diretamente no código!
# dbutils.secrets.get(scope="producao", key="minha-senha")

# 4. Use --output JSON para processar resultados em scripts
CLUSTER_ID=$(databricks clusters list --output JSON | \
  python3 -c "import sys,json; clusters=json.load(sys.stdin)['clusters']; \
  print(next(c['cluster_id'] for c in clusters if c['cluster_name']=='meu-cluster'))")

# 5. Configure múltiplos perfis para separar ambientes
databricks clusters list --profile dev
databricks clusters list --profile producao

# 6. Monitore jobs com polling automático
# Ver exemplos em: exemplos/pipeline_completo.sh
```

---

## Referências

- [Documentação oficial Databricks CLI](https://docs.databricks.com/dev-tools/cli/index.html)
- [Referência da API REST Databricks](https://docs.databricks.com/api/workspace/introduction)
- [Databricks CLI GitHub (nova versão)](https://github.com/databricks/cli)
- [Configurar Personal Access Token](https://docs.databricks.com/dev-tools/auth.html)
