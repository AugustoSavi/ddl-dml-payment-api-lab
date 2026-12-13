# ddl-dml-payment-api-lab

Fonte única do schema (DDL), de dados de exemplo (DML) e da infra de dados
(MariaDB + Redis) da Payment API. O repo da aplicação
(`spring-payment-api-lab`) **não** carrega mais Flyway nem manifestos de
banco: ele só consome o schema já aplicado.

## Por que MariaDB (e não Postgres)

O kernel do Galaxy A50 (SM-A505GT) tem `# CONFIG_SYSVIPC is not set`;
o Postgres morre com `could not create shared memory segment` em qualquer
runtime. O MariaDB/InnoDB usa mmap anônimo e funciona no aparelho.

## Conteúdo

| caminho                          | o que é                                             |
| -------------------------------- | --------------------------------------------------- |
| `db/migration/V1__ledger_entries.sql` | DDL da tabela `ledger_entries` (única do domínio) |
| `db/examples/sample-entries.sql` | DML de exemplo (lançamentos + saldo de conferência) |
| `k8s/mariadb.yaml`               | StatefulSet MariaDB 11 (PVC local-path 512Mi) + Service ClusterIP |
| `k8s/redis.yaml`                 | Deployment Redis 7 (cache de saldo, sem persistência) |

## Aplicar (ordem)

```sh
# 1. Secret do banco (namespace apps; nunca versionar a senha)
kubectl -n apps create secret generic payment-db \
  --from-literal=DB_USER=payment \
  --from-literal=DB_NAME=payment \
  --from-literal=DB_PASSWORD=<senha>

# 2. Infra
kubectl apply -f k8s/

# 3. Schema (DDL) — via cliente temporário ou exec no pod
kubectl -n apps exec -i mariadb-0 -- mariadb -u payment -p"$DB_PASSWORD" payment \
  < db/migration/V1__ledger_entries.sql

# 4. (opcional, dev) dados de exemplo
kubectl -n apps exec -i mariadb-0 -- mariadb -u payment -p"$DB_PASSWORD" payment \
  < db/examples/sample-entries.sql
```

Notas de operação no A50 (já refletidas nos manifestos):

- Probes generosos no MariaDB: init frio é lento e o timeout default de 1s
  do probe matava o container no meio do init.
- `--performance-schema=OFF` e buffer pool 64M: footprint pequena.
- Redis sem persistência (`--save "" --appendonly no`): é só cache de saldo;
  se cair, reconstrói do MariaDB.
