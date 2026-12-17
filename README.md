# Assistente para corretores: estudo de caso AWS

Arquitetura proposta inspirada no [caso público Tegra/BHS](https://bhs.com.br/portfolio/tegra-assistente-ia-whatsapp/). Material de apresentação: **sem implantação ou execução da aplicação**. Não representa a implementação interna da BHS.

## O recorte de código

**Pergunta + empreendimento → Lambda → Bedrock Knowledge Base → resposta + fontes.**

- `main.tf`: Lambda, role/permissões IAM e grupo de logs. A base já deve existir; seu ID e o ARN do modelo entram por variáveis.
- `handler.js`: valida uma entrada interna, aplica filtro por empreendimento, consulta o Bedrock e retorna resposta/fontes ou um estado de erro.
- `docs/arquitetura.png`: desenho da solução completa proposta. O código cobre somente o recorte acima.

![Arquitetura proposta](docs/arquitetura.png)

## Exemplo de entrada, apenas para leitura

```json
{
  "pergunta": "O Residencial Aurora tem piscina?",
  "empreendimento": "aurora"
}
```

Não há resposta de exemplo apresentada como saída real. Ela dependeria do documento indexado e do modelo.

A fonte teria um arquivo de metadados do Bedrock, associado ao documento, com esta estrutura ilustrativa:

```json
{
  "metadataAttributes": {
    "empreendimento": "aurora",
    "documento": "Memorial do Residencial Aurora"
  }
}
```

O campo `empreendimento` precisa estar disponível para filtro no índice. `documento` é um rótulo para exibir a fonte, não uma URL pública.

## Como explicar em poucos minutos

1. Mostre a arquitetura completa e delimite o recorte.
2. No Terraform, explique a identidade da Lambda, a permissão de consulta e a retenção de logs.
3. Mostre a ligação entre `handler = "handler.handler"` e `exports.handler`.
4. No JavaScript, percorra validação, filtro, chamada ao Bedrock, fontes e erro.
5. Termine distinguindo o código ilustrativo dos recursos que só aparecem no desenho.

## Limites intencionais

Não estão implementados: WhatsApp, filas, autorização de corretores, histórico, idempotência, envio de imagens, administração, Guardrails ou alarmes. O exemplo não cria a Knowledge Base, seus documentos, índice vetorial, role do Bedrock ou modelo. A entrada é um contrato interno simplificado, não o envelope de SNS/SQS ou API Gateway. O retorno também é um objeto interno, não uma resposta HTTP.

O filtro de empreendimento delimita a busca; **não autoriza o usuário**. A presença de referências também não comprova que toda a resposta esteja correta. O fallback sem fontes é uma proteção simples, não uma avaliação de qualidade completa.

A chamada tem uma tentativa e limite de 20 segundos; a Lambda tem timeout de 30 segundos. Esses limites são configurações ilustrativas, não a meta de latência de 15 segundos nem tempos medidos. O tratamento de erro retorna um estado ao chamador. Para uma integração futura com SQS, o contrato precisaria sinalizar falhas adequadamente para permitir retentativas; este código não deve ser ligado diretamente à fila como está.

`bedrock:RetrieveAndGenerate` não suporta escopo por ARN de recurso na tabela de autorização IAM. Por isso, sua política usa `Resource: "*"`, com condição de região. Isso não equivale a `bedrock:*`, mas também **não restringe a permissão a uma única Knowledge Base**. O identificador nas variáveis é configuração, não controle IAM. Logs ficam restritos ao grupo da função.

A proposta assume uma Knowledge Base vetorial compatível com `RetrieveAndGenerate`, já sincronizada, modelo/perfil disponível e acesso configurado na região escolhida. O código usa o SDK v3 incluído no runtime da Lambda para manter apenas dois arquivos de código. Em uma entrega real, as dependências deveriam ser empacotadas com versões controladas.

## Estado da revisão

Arquivos revisados para coerência com a documentação e entre si. A sintaxe do JavaScript foi verificada com `node --check`, sem carregar ou executar a aplicação. Nenhum recurso provisionado, nenhuma aplicação executada e nenhuma chamada ao Bedrock realizada. Terraform não inicializado, planejado ou aplicado. Não há alegação de validação funcional ou de integração.

## Referências técnicas

- [RetrieveAndGenerate](https://docs.aws.amazon.com/bedrock/latest/APIReference/API_agent-runtime_RetrieveAndGenerate.html)
- [Autorização IAM do Bedrock](https://docs.aws.amazon.com/service-authorization/latest/reference/list_bedrock.html)
- [Runtime Node.js e SDK na Lambda](https://docs.aws.amazon.com/lambda/latest/dg/lambda-nodejs.html)
- [Recurso Terraform da Lambda](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lambda_function)
