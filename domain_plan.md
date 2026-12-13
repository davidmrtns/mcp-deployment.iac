# Plano de implementação — Domínio próprio, HTTPS e integração Cloudflare + AWS com Terraform

## 1. Objetivo

Implementar o gerenciamento de DNS e HTTPS para aplicações hospedadas na AWS, utilizando o domínio `davidmrtns.dev`, com infraestrutura gerenciada por Terraform.

A arquitetura deve integrar:

- **Cloudflare:** gerenciamento de DNS, proxy e proteção de tráfego.
- **AWS Certificate Manager (ACM):** emissão e renovação automática de certificados TLS.
- **Application Load Balancer (ALB):** terminação HTTPS e encaminhamento de requisições.
- **Amazon ECS / Fargate:** execução das aplicações em containers.
- **Terraform:** provisionamento e gerenciamento de todos os recursos necessários.

O objetivo final é permitir que diferentes aplicações utilizem subdomínios próprios, mantendo o DNS centralizado na Cloudflare e a infraestrutura de hospedagem na AWS.

Exemplos:

- `api.davidmrtns.dev`
- `mcp.davidmrtns.dev`
- `advbox.mcp.davidmrtns.dev`
- `github.mcp.davidmrtns.dev`

O domínio raiz `davidmrtns.dev` e `www.davidmrtns.dev` já estão configurados no Cloudflare Pages e devem continuar funcionando normalmente.

---

## 2. ETAPA OBRIGATÓRIA: Auditoria da arquitetura existente

Antes de realizar qualquer alteração, analise integralmente a estrutura atual do código Terraform e da infraestrutura existente.

**Não assuma que a arquitetura proposta neste documento corresponde exatamente à implementação atual.**

Investigue:

1. Estrutura de diretórios e módulos Terraform.
2. Providers e versões utilizadas.
3. Ambientes existentes (dev, staging, production etc.).
4. Configuração de networking, VPC, subnets públicas e privadas.
5. Configuração de Security Groups e regras de firewall.
6. Recursos ECS, clusters, services, tasks e Fargate.
7. Existência de Application Load Balancers e Target Groups.
8. Listeners HTTP/HTTPS e regras de roteamento.
9. Gerenciamento atual de certificados e DNS.
10. Backend e organização do Terraform State.
11. Variáveis, outputs, locals e convenções existentes.
12. Integrações com Cloudflare, Route 53 ou outros provedores, caso existam.

### Resultado esperado da auditoria

Produza um diagnóstico contendo:

- Arquitetura atual identificada.
- Recursos que já atendem aos requisitos.
- Recursos ausentes ou incompletos.
- Incompatibilidades entre a arquitetura atual e o plano proposto.
- Alterações necessárias para integrar DNS e HTTPS.
- Possíveis impactos nos ambientes existentes.
- Estratégia recomendada de implementação.

### Regras importantes

- Reutilize módulos e recursos existentes sempre que possível.
- Não crie recursos duplicados sem necessidade.
- Não substitua componentes funcionais apenas para seguir literalmente este plano.
- Preserve convenções, padrões de nomenclatura e organização do projeto.
- Se a arquitetura atual utilizar uma abordagem diferente de ECS + ALB, avalie como implementar o mesmo objetivo respeitando a arquitetura existente.
- Se houver múltiplos ambientes, determine como certificados, DNS e endpoints devem ser separados entre eles.

Após a auditoria, adapte o plano e implemente a solução mais adequada à arquitetura encontrada.

---

## 3. Integração Cloudflare + Terraform

A Cloudflare continuará sendo responsável pelo gerenciamento DNS do domínio.

O domínio está registrado na Name.com, mas seus nameservers já foram delegados para a Cloudflare.

### Provider

Adicionar ou reutilizar o provider oficial da Cloudflare:

`cloudflare/cloudflare`

Utilizar uma versão compatível com a estrutura existente do projeto.

Configurar autenticação por API Token, com permissões mínimas necessárias:

- Zone: Read.
- DNS: Edit.

O token deve ser armazenado de maneira segura, por exemplo, em variável de ambiente ou secret do ambiente de execução.

Nunca armazenar tokens diretamente no código Terraform ou versioná-los no Git.

### Zone ID

Obter e configurar o Zone ID correspondente a `davidmrtns.dev`.

Evitar hardcoding de identificadores que possam ser obtidos por variáveis ou data sources.

### Registros DNS

Implementar o gerenciamento dos registros necessários por Terraform.

Os registros de validação do ACM devem ser criados com:

- Tipo CNAME.
- Proxy desativado (`proxied = false`).
- TTL automático ou compatível com a API da Cloudflare.

Os registros de aplicação devem apontar para os endpoints apropriados da infraestrutura AWS.

Quando aplicável, utilizar:

- Tipo CNAME.
- Destino: DNS name do ALB.
- Proxy habilitado (`proxied = true`).

Não alterar ou remover os registros existentes do domínio raiz e do `www`, que pertencem à configuração do Cloudflare Pages.

---

## 4. Certificados HTTPS — AWS Certificate Manager

Utilizar o AWS Certificate Manager para solicitar e gerenciar certificados públicos.

### Requisitos

- Certificados públicos gratuitos para utilização nos serviços AWS compatíveis.
- Validação de domínio via DNS.
- Integração com os registros DNS da Cloudflare.
- Renovação automática.
- Gerenciamento integral via Terraform.

### Domínios

Avaliar a melhor estratégia de certificados para os subdomínios existentes e futuros.

Considerar:

- Certificados individuais por aplicação.
- Certificado SAN contendo múltiplos subdomínios.
- Certificados wildcard quando fizerem sentido.

Exemplo de wildcard:

`*.davidmrtns.dev`

Esse certificado cobre `api.davidmrtns.dev`, mas não cobre `advbox.mcp.davidmrtns.dev`.

Para esse último caso, seria necessário um certificado específico ou outro wildcard adequado, como `*.mcp.davidmrtns.dev`.

Não solicitar certificados redundantes sem justificativa arquitetural.

### Validação DNS

Implementar automaticamente:

1. Solicitação do certificado ACM.
2. Leitura de `domain_validation_options`.
3. Criação dos registros CNAME de validação na Cloudflare.
4. Espera pela emissão do certificado.
5. Disponibilização do ARN para utilização pelos listeners HTTPS.

Os registros CNAME de validação devem permanecer DNS-only, sem proxy.

Garantir que os recursos de validação tenham dependências Terraform apropriadas.

### Região AWS

O certificado ACM deve estar na mesma região do ALB que irá utilizá-lo.

Caso existam ALBs em regiões diferentes, avaliar a necessidade de certificados regionais independentes.

---

## 5. Application Load Balancer e HTTPS

Se a arquitetura atual utilizar ALB, adaptar os recursos existentes.

Caso não exista, avaliar sua criação de acordo com os requisitos de networking e hospedagem identificados na auditoria.

### Listener HTTPS

Configurar:

- Porta: 443.
- Protocolo: HTTPS.
- Certificado: ARN do ACM.
- Política TLS moderna e compatível com os requisitos da aplicação.
- Encaminhamento para o Target Group apropriado.

### Listener HTTP

Configurar redirecionamento permanente:

- Porta de origem: 80.
- Porta de destino: 443.
- Protocolo: HTTPS.
- Status: HTTP 301.

Assim, requisições HTTP serão redirecionadas automaticamente para HTTPS.

### Segurança

Revisar Security Groups:

- ALB: permitir tráfego nas portas 80 e 443 conforme a estratégia de exposição.
- ECS: permitir tráfego somente a partir do Security Group do ALB, na porta utilizada pela aplicação.
- Não expor desnecessariamente as portas internas dos containers.

Manter comunicação interna HTTP entre ALB e containers quando adequado.

---

## 6. DNS das aplicações

Para cada aplicação hospedada na AWS, configurar o subdomínio correspondente.

Exemplo:

| Subdomínio | Destino | Serviço |
|---|---|---|
| `api.davidmrtns.dev` | ALB | API principal |
| `mcp.davidmrtns.dev` | ALB | MCP Gateway |
| `advbox.mcp.davidmrtns.dev` | ALB | MCP Advbox |
| `github.mcp.davidmrtns.dev` | ALB | MCP GitHub |

A tabela é ilustrativa. A implementação deve respeitar os serviços efetivamente existentes no projeto.

### Roteamento

Quando houver múltiplas aplicações compartilhando um ALB, utilizar regras de Host Header para encaminhar cada hostname ao Target Group correspondente.

Exemplo:

- `api.davidmrtns.dev` → Target Group da API.
- `mcp.davidmrtns.dev` → Target Group do MCP Gateway.
- `advbox.mcp.davidmrtns.dev` → Target Group do serviço Advbox.

Evitar criar um ALB separado para cada aplicação sem necessidade.

Priorizar compartilhamento de infraestrutura quando isso não comprometer isolamento, segurança, disponibilidade ou requisitos operacionais.

---

## 7. Configuração SSL/TLS na Cloudflare

Configurar a comunicação entre Cloudflare e AWS de maneira segura.

### Modo SSL/TLS

Utilizar:

`Full (strict)`

Isso garante:

- HTTPS entre o visitante e a Cloudflare.
- HTTPS entre a Cloudflare e o ALB.
- Validação do certificado apresentado pela origem.

O ALB deverá apresentar um certificado válido para o hostname acessado.

### Proxy

Para os registros das aplicações:

- Utilizar proxy habilitado quando apropriado.
- Garantir que os registros de validação ACM permaneçam DNS-only.

Avaliar limitações de protocolos, portas e serviços que precisem de acesso direto, especialmente para servidores MCP que utilizem conexões persistentes ou streaming.

Não habilitar Full (strict) antes de confirmar que o certificado de origem foi emitido e está instalado no ALB.

---

## 8. Organização Terraform

Adaptar a implementação à estrutura existente.

Como referência, uma possível organização seria:

```text
infrastructure/
├── environments/
│   ├── dev/
│   ├── staging/
│   └── prod/
│
├── modules/
│   ├── networking/
│   ├── ecs/
│   ├── alb/
│   ├── acm/
│   └── dns/
│
├── providers.tf
├── variables.tf
└── outputs.tf
```

Não reorganizar toda a infraestrutura caso a estrutura atual já tenha uma organização adequada.

### Modularização

Separar responsabilidades de maneira coerente:

- ACM: certificados e validação.
- DNS: registros Cloudflare.
- ALB: listeners, regras e Target Groups.
- ECS: aplicações e serviços.

Evitar dependências circulares entre módulos.

Manter os recursos reutilizáveis entre ambientes sempre que possível.

### Variáveis e secrets

Parametrizar:

- Cloudflare Zone ID.
- Cloudflare API Token.
- Região AWS.
- Domínios e subdomínios.
- Certificados e configurações de roteamento.
- IDs de recursos existentes quando necessário.

Não versionar credenciais, tokens ou arquivos de state contendo dados sensíveis.

---

## 9. Execução e validação

Após implementar as alterações:

1. Executar `terraform fmt`.
2. Executar `terraform validate`.
3. Executar verificações adicionais disponíveis no projeto.
4. Executar `terraform plan` em cada ambiente aplicável.
5. Revisar as alterações propostas.
6. Executar `terraform apply` nos ambientes apropriados.

### Segurança durante o Apply

O objetivo é aplicar efetivamente as mudanças, não apenas gerar código ou apresentar sugestões.

Entretanto:

- Não remover recursos existentes sem necessidade.
- Não substituir recursos de produção sem justificativa.
- Não destruir ou recriar VPCs, ECS clusters, bancos de dados, ALBs ou recursos persistentes desnecessariamente.
- Não executar operações que possam causar downtime evitável.
- Se o plano indicar destruição, substituição inesperada ou alteração de recursos críticos, interromper e apresentar o impacto antes de prosseguir.
- Se houver mudanças destrutivas necessárias, explicar o motivo e solicitar aprovação antes de executá-las.
- Preservar o Terraform State e seu backend atual.
- Não executar `terraform destroy`.

Se a autenticação ou permissões necessárias estiverem indisponíveis, identificar exatamente o bloqueio e informar quais credenciais ou permissões são necessárias. Não simular uma execução bem-sucedida.

---

## 10. Critérios de aceite

A implementação será considerada concluída quando:

- [ ] A arquitetura existente tiver sido auditada.
- [ ] O plano tiver sido adaptado às características reais do projeto.
- [ ] O Terraform gerenciar os registros DNS necessários na Cloudflare.
- [ ] O ACM emitir certificados válidos.
- [ ] A validação DNS funcionar automaticamente.
- [ ] O ALB utilizar os certificados apropriados.
- [ ] HTTP redirecionar para HTTPS.
- [ ] As aplicações puderem ser acessadas pelos subdomínios configurados.
- [ ] O roteamento por hostname funcionar corretamente, quando aplicável.
- [ ] A Cloudflare estiver configurada com Full (strict) para os hostnames aplicáveis.
- [ ] A renovação automática dos certificados estiver preservada.
- [ ] Os ambientes existentes continuarem funcionando.
- [ ] `terraform validate` e demais verificações passarem.
- [ ] As alterações tiverem sido efetivamente aplicadas com Terraform.

---

## 11. Relatório final obrigatório

Ao terminar, apresentar:

1. Resumo da arquitetura encontrada inicialmente.
2. Principais diferenças entre o plano proposto e a arquitetura real.
3. Alterações implementadas.
4. Arquivos Terraform criados ou modificados.
5. Recursos AWS criados ou reutilizados.
6. Registros DNS criados ou modificados.
7. Certificados emitidos e respectivos domínios.
8. Ambientes em que as alterações foram aplicadas.
9. Resultado do `terraform plan` e `terraform apply`.
10. Testes de HTTPS, DNS e roteamento realizados.
11. Pendências, limitações ou ações manuais necessárias.

**Instrução final:** execute o trabalho de ponta a ponta. Não se limite a produzir uma proposta ou exemplos de código. Analise o projeto existente, adapte a solução, implemente as mudanças, valide e aplique a infraestrutura de forma segura, respeitando as ressalvas de operações destrutivas descritas neste documento.