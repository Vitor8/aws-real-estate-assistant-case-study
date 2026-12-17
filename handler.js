// Recorte ilustrativo: entrada interna, já autorizada. Não é um webhook.
const {
  BedrockAgentRuntimeClient,
  RetrieveAndGenerateCommand,
} = require("@aws-sdk/client-bedrock-agent-runtime");

// Reutiliza o cliente; uma tentativa mantém o tratamento deste exemplo simples.
const bedrock = new BedrockAgentRuntimeClient({ maxAttempts: 1 });

exports.handler = async (event, context) => {
  const pergunta = event?.pergunta;
  const empreendimento = event?.empreendimento;

  // 1. Validar o contrato. Isso NÃO autentica ou autoriza o usuário.
  if (typeof pergunta !== "string" || !pergunta.trim() || pergunta.length > 1000 ||
      typeof empreendimento !== "string" || !/^[a-z0-9-]{1,60}$/.test(empreendimento)) {
    return { status: "entrada_invalida", mensagem: "Informe pergunta e empreendimento válidos." };
  }

  try {
    // 2. Consultar documentos apenas do empreendimento indicado.
    const resultado = await bedrock.send(new RetrieveAndGenerateCommand({
      input: { text: pergunta.trim() },
      retrieveAndGenerateConfiguration: {
        type: "KNOWLEDGE_BASE",
        knowledgeBaseConfiguration: {
          knowledgeBaseId: process.env.KNOWLEDGE_BASE_ID,
          modelArn: process.env.MODEL_ARN,
          retrievalConfiguration: {
            vectorSearchConfiguration: {
              numberOfResults: 3,
              filter: { equals: { key: "empreendimento", value: empreendimento } },
            },
          },
          generationConfiguration: {
            inferenceConfig: { textInferenceConfig: { maxTokens: 400 } },
          },
        },
      },
    }), { abortSignal: AbortSignal.timeout(20000) });

    // 3. Devolver resposta e nomes de fontes, sem expor endereços do bucket.
    const referencias = (resultado.citations ?? []).flatMap(c => c.retrievedReferences ?? []);
    const fontes = [...new Set(referencias.map(r => r.metadata?.documento ?? "Documento consultado"))];
    if (!resultado.output?.text || fontes.length === 0) {
      return { status: "sem_fonte", resposta: "Não encontrei uma resposta com fonte. Consulte a equipe responsável.", fontes: [] };
    }
    return { status: "ok", resposta: resultado.output.text, fontes };
  } catch (erro) {
    // 4. Registrar somente identificação técnica; sem pergunta ou conversa.
    console.error(JSON.stringify({
      evento: "falha_consulta_bedrock",
      requestId: context?.awsRequestId,
      tipo: erro.name,
    }));
    return { status: "erro", mensagem: "Não foi possível consultar a base neste momento." };
  }
};
