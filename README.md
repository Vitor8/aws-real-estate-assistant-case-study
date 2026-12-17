# Assistente de IA para corretores na AWS

Uma proposta de assistente no WhatsApp para ajudar corretores a encontrar informações sobre empreendimentos, consultar materiais oficiais e responder às dúvidas dos clientes com mais agilidade.

O projeto combina uma arquitetura AWS com um exemplo enxuto de implementação em **Terraform e Node.js**, centrado na consulta a documentos pelo **Amazon Bedrock**.

## Contexto: informação na ponta do atendimento

Este estudo é inspirado no [caso da Tegra Incorporadora publicado pela BHS](https://bhs.com.br/portfolio/tegra-assistente-ia-whatsapp/). A operação comercial descrita depende de corretores com acesso a informações atualizadas sobre diferentes empreendimentos.

No cenário apresentado pela BHS, os materiais estavam distribuídos entre documentos e fontes de consulta. Os corretores precisavam fazer buscas manuais e recorrer aos coordenadores para esclarecer dúvidas, criando atrasos e inconsistências no atendimento.

Este repositório propõe uma arquitetura própria na AWS para explorar esse problema em escala reduzida. Não representa a implementação interna da BHS ou da Tegra.

## O desafio

Durante uma conversa comercial, uma pergunta simples pode interromper o atendimento: qual é a metragem de uma planta? O empreendimento tem piscina? Onde está a imagem da área de lazer?

Neste estudo, o desafio é tornar essas informações acessíveis no próprio canal de trabalho do corretor, com três objetivos:

- **Reduzir o esforço de consulta:** localizar a informação sem percorrer vários arquivos a cada pergunta.
- **Dar contexto às respostas:** relacionar a dúvida ao empreendimento correto e identificar a fonte utilizada.
- **Aumentar a autonomia do corretor:** reservar o apoio da coordenação para situações que realmente precisam de análise humana.

## A solução proposta

O assistente recebe perguntas em linguagem natural pelo WhatsApp e consulta uma base de conhecimento organizada por empreendimento. A resposta é elaborada a partir dos trechos recuperados dos documentos, com identificação das fontes disponíveis.

A abordagem utiliza **RAG — Retrieval-Augmented Generation**, ou geração aumentada por recuperação. Antes de gerar a resposta, o sistema busca informações relevantes na base. Isso permite incorporar o conteúdo dos empreendimentos sem precisar treinar um modelo específico para cada um.

A arquitetura contempla:

- **Acesso para corretores autorizados**, verificado antes da consulta.
- **Contexto de conversa**, para relacionar perguntas de acompanhamento ao empreendimento em discussão.
- **Consulta filtrada por empreendimento**, reduzindo a mistura de informações entre imóveis.
- **Envio de imagens cadastradas**, como fachada e áreas de lazer.
- **Administração dos materiais**, com atualização dos documentos e acompanhamento da indexação.
- **Tratamento de falhas e observabilidade**, com filas, controle de processamento, logs e alarmes.

Quando o empreendimento não estiver claro, o comportamento previsto é pedir esclarecimento. Quando a base não oferecer sustentação para uma resposta, o assistente deve reconhecer a limitação e orientar a consulta à equipe responsável. RAG e controles de conteúdo ajudam a reduzir erros, mas a qualidade factual ainda precisa ser avaliada.

## Benefícios esperados e avaliação

A proposta busca reduzir o tempo gasto procurando informações, tornar as fontes mais rastreáveis e diminuir consultas repetitivas à coordenação.

Para avaliar uma futura implantação, seriam acompanhados:

| Dimensão | Indicadores propostos |
|---|---|
| Agilidade | Tempo de resposta e tempo necessário para localizar uma informação |
| Qualidade | Correção das respostas, adequação das fontes e tratamento de perguntas sem resposta na base |
| Autonomia | Perguntas resolvidas pelo assistente e casos encaminhados à equipe responsável |
| Operação | Erros, mensagens pendentes, latência e custo por consulta |

**Este estudo não foi implantado nem passou por um piloto.** Os benefícios são objetivos de projeto, sem resultados medidos neste repositório.

## Escopo do estudo

O dimensionamento parte de **três empreendimentos fictícios, dez corretores e aproximadamente cem perguntas por dia**. São premissas do exercício, não números da operação da Tegra.

O atendimento proposto cobre características dos imóveis e imagens cadastradas. Preços em tempo real, disponibilidade de unidades, reservas e pagamentos ficam fora deste escopo, pois exigiriam integração com fontes transacionais atualizadas.

## Tecnologias da arquitetura

| Responsabilidade | Tecnologias propostas |
|---|---|
| Canal de atendimento | AWS End User Messaging Social, integrado ao WhatsApp |
| Recebimento e processamento de eventos | Amazon SNS, Amazon SQS e AWS Lambda |
| Consulta e geração de respostas | Amazon Bedrock Knowledge Bases, modelo no Bedrock e Guardrails |
| Documentos, imagens e índice vetorial | Amazon S3 e Amazon S3 Vectors |
| Acessos, contexto e estados de processamento | Amazon DynamoDB |
| Administração do conteúdo | Amazon CloudFront, S3, Cognito, API Gateway e Lambda |
| Segurança e operação | AWS IAM, Amazon CloudWatch e AWS Budgets |
| Infraestrutura e aplicação | Terraform e Node.js |

## Diagrama de arquitetura

O desenho separa o atendimento ao corretor, a administração do conteúdo e os controles de operação. Representa a solução proposta completa; o código disponível implementa um recorte ilustrativo da consulta ao Bedrock.

![Arquitetura AWS proposta para o assistente de corretores](docs/arquitetura.png)

[Ampliar o diagrama](docs/arquitetura.png)

## Código do projeto

O exemplo concentra-se no seguinte fluxo:

**Pergunta + empreendimento → AWS Lambda → Amazon Bedrock Knowledge Base → resposta + fontes**

### `handler.js` — consulta à base de conhecimento

O [handler.js](handler.js) contém a lógica em Node.js. Ele valida a entrada, aplica o filtro de empreendimento, chama a operação `RetrieveAndGenerate` e retorna a resposta com os nomes das fontes disponíveis. Também trata ausência de referências e falhas da chamada.

Exemplo do contrato de entrada:

```json
{
  "pergunta": "O Residencial Aurora tem piscina?",
  "empreendimento": "aurora"
}
```

Os documentos devem estar indexados com metadados correspondentes. Um arquivo de metadados associado ao documento poderia conter:

```json
{
  "metadataAttributes": {
    "empreendimento": "aurora",
    "documento": "Memorial do Residencial Aurora"
  }
}
```

O identificador delimita a busca, enquanto `documento` fornece um nome legível para a fonte. O filtro não substitui a autorização do usuário. A entrada e o retorno são objetos internos; este arquivo não é um webhook do WhatsApp nem um consumidor de SQS.

### `main.tf` — infraestrutura da função

O [main.tf](main.tf) descreve os recursos necessários para esse recorte:

- Função AWS Lambda com runtime Node.js, timeout e variáveis de ambiente.
- Role IAM e política de acesso à operação de consulta do Bedrock.
- Grupo de logs no CloudWatch com retenção de sete dias.
- Empacotamento do arquivo JavaScript para a função.

A região, o identificador de uma Knowledge Base existente e o ARN do modelo ou perfil de inferência são parâmetros. A base, seus documentos e seu índice não são criados por esse Terraform.

A política permite `bedrock:RetrieveAndGenerate` com condição de região. Essa ação exige `Resource: "*"` por não oferecer autorização por ARN de recurso; portanto, a permissão não fica restrita a uma única base. A gravação de logs é delimitada ao grupo da função.

## Estado da implementação

O repositório contém um **exemplo ilustrativo, sem implantação**. A sintaxe do JavaScript foi verificada; não houve execução da aplicação, chamadas ao Bedrock ou execução de `terraform plan`/`apply`.

WhatsApp, filas, autorização, histórico, idempotência, imagens, administração, Guardrails e alarmes permanecem no desenho arquitetural. O exemplo pressupõe uma base vetorial sincronizada e compatível com `RetrieveAndGenerate`, além de acesso ao modelo na região escolhida.

O código usa o SDK v3 incluído no runtime da Lambda. Uma implementação operacional precisaria controlar as versões das dependências, adaptar o contrato de erros ao canal de entrada e validar segurança, recuperação e qualidade das respostas.

## Referências

- [Caso de inspiração: assistente de IA para corretores da Tegra — BHS](https://bhs.com.br/portfolio/tegra-assistente-ia-whatsapp/)
- [Amazon Bedrock — RetrieveAndGenerate](https://docs.aws.amazon.com/bedrock/latest/APIReference/API_agent-runtime_RetrieveAndGenerate.html)
- [Amazon Bedrock — permissões IAM](https://docs.aws.amazon.com/service-authorization/latest/reference/list_bedrock.html)
- [AWS Lambda — runtime Node.js](https://docs.aws.amazon.com/lambda/latest/dg/lambda-nodejs.html)
- [Terraform — recurso AWS Lambda](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lambda_function)
