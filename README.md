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
| `db/migration/V2__app_least_privilege.sql` | Revoga `ALL` do usuário da app; deixa só `SELECT, INSERT` em `payment.*` (rodar como root) |
| `db/examples/sample-entries.sql` | DML de exemplo (lançamentos + saldo de conferência) |
| `k8s/mariadb.yaml`               | StatefulSet MariaDB 11 (PVC local-path 512Mi) + Service ClusterIP |
| `k8s/redis.yaml`                 | Deployment Redis 7 (cache de saldo, sem persistência) |

## Aplicar (ordem)

```sh
# 1. Secrets do banco (namespace apps; nunca versionar senhas)
#    - payment-db-root: senha do root, separada da senha da aplicação.
#    - payment-db (DB_USER/DB_NAME/DB_PASSWORD da app) é criado e rotacionado
#      automaticamente pelo External Secrets Operator a partir do Vault —
#      NÃO criar à mão. Ver home-server/vault/README.md.
kubectl -n apps create secret generic payment-db-root \
  --from-literal=MARIADB_ROOT_PASSWORD=<senha-root>

# 2. Infra (o Secret payment-db precisa existir antes do 1º boot do MariaDB:
#    em instalação nova ele vem do passo Vault/ESO do home-server)
kubectl apply -f k8s/

# 3. Schema (DDL) — senha lida do Secret pelo nome, nunca digitada em log
DB_PASSWORD=$(kubectl -n apps get secret payment-db \
  -o jsonpath='{.data.DB_PASSWORD}' | base64 -d)
kubectl -n apps exec -i mariadb-0 -- mariadb -u payment -p"$DB_PASSWORD" payment \
  < db/migration/V1__ledger_entries.sql

# 4. Least-privilege do usuário da aplicação (como root; idempotente):
#    a app só precisa de SELECT/INSERT no ledger append-only.
ROOT_PASSWORD=$(kubectl -n apps get secret payment-db-root \
  -o jsonpath='{.data.MARIADB_ROOT_PASSWORD}' | base64 -d)
kubectl -n apps exec -i mariadb-0 -- mariadb -uroot -p"$ROOT_PASSWORD" \
  < db/migration/V2__app_least_privilege.sql

# 5. (opcional, dev) dados de exemplo
kubectl -n apps exec -i mariadb-0 -- mariadb -u payment -p"$DB_PASSWORD" payment \
  < db/examples/sample-entries.sql
```

Notas de operação no A50 (já refletidas nos manifestos):

- Probes generosos no MariaDB: init frio é lento e o timeout default de 1s
  do probe matava o container no meio do init.
- `--performance-schema=OFF` e buffer pool 64M: footprint pequena.
- Redis sem persistência (`--save "" --appendonly no`): é só cache de saldo;
  se cair, reconstrói do MariaDB. AUTH obrigatório via Secret `redis-auth`
  (chave `REDIS_PASSWORD`, sincronizado do Vault KV pelo ESO — ver
  `home-server/vault/README.md`); a aplicação lê a mesma chave via envFrom.
