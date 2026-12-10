# azure-vm-monitoring-iac

Monitoramento de máquina virtual no **Azure** descrito como código em **Bicep**: Log Analytics, Azure Monitor Agent com regra de coleta de dados, alertas de exclusão de VM e de CPU alta, Activity Log da assinatura no workspace e consultas KQL prontas. Um comando sobe tudo e outro apaga tudo.

> *Azure VM monitoring as code (Bicep): Log Analytics, Azure Monitor Agent with a data collection rule, activity-log and metric alerts, and ready-to-use KQL queries.*

![validate](https://github.com/danielvasco29/azure-vm-monitoring-iac/actions/workflows/validate.yml/badge.svg)

> **Status:** em validação. Os templates passam no build e no lint do Bicep (verificação automática); o deploy completo numa assinatura de teste ainda está em andamento.

## Por que existe

Este repositório começou como as anotações de um desafio de monitoramento de VMs do curso AZ-104, feito à mão pelo portal ([captura original](images/monitor.png)). Clicar no portal ensina o conceito, mas não deixa nada reproduzível: ninguém sabe exatamente o que foi configurado, e refazer em outro ambiente é repetir tudo.

Aqui o mesmo cenário virou código revisável e repetível. Isso permite três coisas:

- **Reproduzir o ambiente** em qualquer assinatura, com os mesmos parâmetros.
- **Revisar mudanças** antes de aplicar, como qualquer outro código.
- **Apagar sem resto** ao fim do teste: tudo fica num único grupo de recursos.

## Arquitetura

```mermaid
flowchart LR
    subgraph RG[rg-prefixo]
        VM[VM Linux<br/>sem IP público<br/>identidade gerenciada] -->|Azure Monitor Agent| DCR[Regra de coleta<br/>Perf + Syslog]
        DCR --> LA[(Log Analytics)]
        VM -.métrica Percentage CPU.-> A2[Alerta CPU > 80%]
        A1[Alerta: VM excluída] --> AG[Grupo de ações<br/>e-mail]
        A2 --> AG
    end
    SUB[Activity Log<br/>da assinatura] --> LA
    SUB -.operação delete.-> A1
```

| Componente | Arquivo | O que faz |
|---|---|---|
| Grupo de recursos e Activity Log | `infra/main.bicep` | Escopo de assinatura: cria o grupo e envia o Activity Log ao workspace |
| Workspace, grupo de ações e DCR | `infra/modules/monitoring-core.bicep` | Define o que é coletado (CPU, memória, disco, syslog de autenticação) e para onde vai |
| VM | `infra/modules/vm.bicep` | Ubuntu 24.04 sem IP público e sem senha, com Azure Monitor Agent e associação à DCR |
| Alertas | `infra/modules/alerts.bicep` | Exclusão de VM no grupo (Activity Log) e CPU média acima de 80% por 5 minutos |
| Consultas | `queries/*.kql` | Exclusões de VM, CPU por hora, VMs sem heartbeat e falhas de login SSH |

**Decisões de projeto:**

- A VM **não tem IP público nem porta liberada**. Os comandos de teste usam `az vm run-command`, que passa pelo plano de controle do Azure.
- A coleta usa o **Azure Monitor Agent com DCR**, o modelo atual. O agente antigo do Log Analytics (MMA) foi descontinuado.
- Os alertas mandam e-mail pelo **esquema comum de alertas**, o mesmo formato para qualquer tipo de alerta.

## Uso

Pré-requisitos: Azure CLI com Bicep (`az bicep install`), permissão de Colaborador na assinatura (o Activity Log exige escopo de assinatura) e uma chave SSH.

```bash
git clone https://github.com/danielvasco29/azure-vm-monitoring-iac
cd azure-vm-monitoring-iac
az login

# 1. Ajuste infra/main.bicepparam (chave pública e e-mail)

# 2. Veja o que será criado, sem criar nada
az deployment sub what-if --location brazilsouth --parameters infra/main.bicepparam

# 3. Crie
az deployment sub create --name vmmon --location brazilsouth --parameters infra/main.bicepparam
```

| Parâmetro | Padrão | Função |
|---|---|---|
| `prefix` | `vmmonlab` | Prefixo dos nomes; o grupo de recursos vira `rg-<prefixo>` |
| `location` | `brazilsouth` | Região |
| `adminPublicKey` | obrigatório | Chave pública SSH (a VM não aceita senha) |
| `alertEmail` | obrigatório | Destino dos alertas |
| `vmSize` | `Standard_B2s` | Tamanho da VM |
| `retentionInDays` | 30 | Retenção do Log Analytics |
| `sendActivityLog` | `true` | Envia o Activity Log da assinatura ao workspace |

## Validação

Cada teste tem resultado esperado. A coleta leva de 5 a 10 minutos para começar depois do deploy.

| Teste | Como | Esperado |
|---|---|---|
| Agente enviando dados | `queries/vm-sem-heartbeat.kql` e `Heartbeat \| take 5` | Heartbeat da VM a cada minuto |
| Alerta de CPU | `az vm run-command invoke -g rg-vmmonlab -n vm-vmmonlab --command-id RunShellScript --scripts "timeout 600 sh -c 'while :; do :; done' &"` | E-mail do alerta em até 10 minutos; `queries/cpu-por-hora.kql` mostra o pico |
| Alerta de exclusão | `az vm delete -g rg-vmmonlab -n vm-vmmonlab --yes` | E-mail do alerta; `queries/vm-excluidas.kql` mostra quem excluiu e de qual IP |

## Custos e limpeza

A VM `Standard_B2s` e a ingestão no Log Analytics geram custo enquanto existirem. Ao terminar, apague tudo:

```bash
az group delete --name rg-vmmonlab --yes
az monitor diagnostic-settings subscription delete --name activitylog-to-vmmonlab --yes
```

O segundo comando remove o envio do Activity Log, que fica na assinatura e não no grupo.

## Licença

MIT
