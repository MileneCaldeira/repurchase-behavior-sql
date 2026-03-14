# 🔄 Repurchase Behavior Analysis — Customer Lifecycle SQL

![SQL](https://img.shields.io/badge/SQL-Server-blue?style=flat-square&logo=microsoftsqlserver)
![Tema](https://img.shields.io/badge/tema-recompra%20·%20LTV%20·%20RFV-informational?style=flat-square)
![Técnica](https://img.shields.io/badge/técnica-window%20functions-9cf?style=flat-square)

> Análise do comportamento de recompra de clientes B2B a partir do histórico de pedidos — com foco em medir o ciclo de compra, identificar padrões por segmento e estimar quando cada cliente deve voltar a comprar.

---

## 🔎 Principais Achados

### Clientes Enterprise compram a cada ~36 dias em média
O ciclo de recompra de clientes no plano **Enterprise** é significativamente mais curto que o dos demais planos — cerca de 36 dias entre pedidos. Clientes **Basic** chegam a 130 dias de intervalo médio, o que explica em parte a maior taxa de churn desse segmento: o relacionamento não tem frequência suficiente para gerar vínculo.

### O ticket médio cresce com a maturidade do relacionamento
Clientes na fase **Mature** (9º pedido em diante) gastam em média 40% a mais por transação do que na fase **Early** (primeiros 3 pedidos). Isso sugere que o investimento em onboarding e early engagement tem retorno direto no LTV — clientes que chegam até o 9º pedido tendem a aumentar o valor ao longo do tempo.

### Há clientes com próxima compra estimada nos próximos 7 dias
Com base no ciclo histórico de cada cliente, é possível calcular a data esperada da próxima compra. Três clientes Enterprise têm compra prevista na próxima semana — o que representa uma oportunidade de ação proativa de CS ou comercial antes que o ciclo seja quebrado.

### O modelo RFV revela quem é realmente valioso vs quem parece ser
Alguns clientes com alta receita total têm recência alta (muito tempo sem comprar) — o que os coloca em posição de risco no ranking RFV. O score composto expõe essa assimetria e permite priorizar ações de forma mais precisa do que olhar só para receita acumulada.

### Clientes com desvio padrão alto de intervalo são os mais imprevisíveis
Além da média, o desvio padrão do intervalo entre pedidos sinaliza consistência. Clientes com intervalos muito variáveis são mais difíceis de antecipar — e tipicamente correspondem a compradores oportunistas, sem padrão claro de necessidade.

---

## 🎯 Contexto

Entender **quando** um cliente vai comprar é tão importante quanto entender **quanto** ele gasta. Este projeto usa o histórico de pedidos para calcular o ciclo de recompra individual, identificar em que fase do relacionamento cada cliente está e construir a base de um modelo RFV (Recência, Frequência, Valor) — tudo em SQL, sem ferramentas externas.

---

## 🗂️ Estrutura do Repositório

```
repurchase-behavior-sql/
│
├── data/
│   └── historico_pedidos.csv       # 105 pedidos de 12 clientes ao longo de 15 meses
│
├── scripts/
│   ├── setup.sql                   # Criação da tabela e carga dos dados
│   └── repurchase_behavior.sql     # Análises organizadas por bloco
│
└── README.md
```

---

## 💡 Destaques Técnicos

**LAG() para calcular intervalo entre pedidos** — captura a data anterior sem subquery:
```sql
DATEDIFF(DAY,
    LAG(data_pedido) OVER (PARTITION BY id_cliente ORDER BY data_pedido),
    data_pedido
) AS dias_desde_ultimo_pedido
```

**Média móvel com ROWS BETWEEN** — suaviza variações de valor por pedido:
```sql
AVG(valor) OVER (
    PARTITION BY id_cliente
    ORDER BY data_pedido
    ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
) AS media_movel_3_pedidos
```

**Score RFV composto com RANK() OVER()** — combina três dimensões em um único indicador:
```sql
RANK() OVER (ORDER BY recencia_dias ASC)
+ RANK() OVER (ORDER BY frequencia DESC)
+ RANK() OVER (ORDER BY valor_total DESC) AS score_rfv
```

**Próxima compra estimada com DATEADD + ciclo histórico:**
```sql
DATEADD(DAY,
    CAST(intervalo_medio_dias AS INT),
    ultimo_pedido
) AS proxima_compra_estimada
```

---

## 🚀 Como Executar

```bash
git clone https://github.com/MileneCaldeira/repurchase-behavior-sql.git
```

No seu client SQL (SSMS, DBeaver, Azure Data Studio):
1. Execute `scripts/setup.sql`
2. Execute `scripts/repurchase_behavior.sql` bloco a bloco

Compatível com **SQL Server**. Adaptações necessárias para MySQL (`LAG` disponível a partir da versão 8.0).

---

## 📅 Série: 28 Dias de Dados

| Dia | Projeto | Foco Analítico |
|-----|---------|----------------|
| ✅ 01 | [sql-consultas-basicas](https://github.com/MileneCaldeira/sql-consultas-basicas) | Filtragem e exploração |
| ✅ 02 | [ecommerce-b2b-sql-analysis](https://github.com/MileneCaldeira/ecommerce-b2b-sql-analysis) | Modelo relacional |
| ✅ 03 | [commercial-kpis-by-dimension](https://github.com/MileneCaldeira/commercial-kpis-by-dimension) | KPIs por dimensão |
| ✅ 04 | [customer-churn-retention-sql](https://github.com/MileneCaldeira/customer-churn-retention-sql) | Churn e retenção |
| ✅ 05 | [repurchase-behavior-sql](.) | Ciclo de recompra e RFV |
| 🔜 06 | Em breve | Stored procedures e automação |
| 🔜 ... | ... | ... |

---

## 👩‍💻 Sobre

**Milene Caldeira** — BI Analyst com foco em dados comerciais, SQL, Power BI e cloud.

[![GitHub](https://img.shields.io/badge/GitHub-MileneCaldeira-black?style=flat-square&logo=github)](https://github.com/MileneCaldeira)
[![LinkedIn](https://img.shields.io/badge/LinkedIn-Conectar-blue?style=flat-square&logo=linkedin)](https://linkedin.com/in/milenecaldeira)
