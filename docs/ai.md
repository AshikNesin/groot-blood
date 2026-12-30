# AI

Ask a language model for text, a typed value or embeddings. The code is the same for every provider.

## Settings

A model is written `provider/model`. `DEFAULT_MODEL` is the one used when a call names none; without it that is `anthropic/claude-sonnet-5-5`. Set the key of each provider you use:

| Provider | Environment |
| -------- | ----------- |
| `anthropic` | `ANTHROPIC_API_KEY` |
| `openai` | `OPENAI_API_KEY` |
| `openrouter` | `OPENROUTER_API_KEY` |
| `groq` | `GROQ_API_KEY` |
| `xai` | `XAI_API_KEY` |
| `mistral` | `MISTRAL_API_KEY` |
| `deepseek` | `DEEPSEEK_API_KEY` |
| `cloudflare-ai-gateway` | `CLOUDFLARE_API_KEY`, `CLOUDFLARE_ACCOUNT_ID`, `CLOUDFLARE_GATEWAY_ID` |

Any other server that speaks OpenAI's chat completions works with an `endpoint`:

```blood
groot.ai.text(prompt: "Hi", model: "local/qwen", endpoint: groot.ai.Endpoint { base_url: "http://localhost:1234/v1" })?
```

A key from the environment is only sent to its own provider. For another address, give `api_key` in the `endpoint`.

## Turn it on

The kit doesn't need AI, so the app provides it:

1. In `app/src/main.blood`, add `groot.ai.Ai.Live` to the layers, after `groot.ratelimit.Limiter.Memory`.
2. In `app/src/routes.blood`, add `groot.ai.Ai` to the `needs` of `Root.Live`.
3. Add `groot.ai.Ai` to the `needs` of your feature's `Live` layer.

## Use it

```blood
@derive(std.Json, std.JsonSchema)
pub struct Recipe {
    /// A short name for the dish
    pub title: str,
    pub steps: Vec<str>,
}

fn recipe(dish: str) -> Recipe needs { groot.ai.Ai, std.Log } fails { http.Answered } {
    groot.ai.object<Recipe>(prompt: "A recipe for $dish") catch { e => fail groot.api.internal(e.message()) }
}
```

The model sees the fields' doc comments, so use them to say what you want. An answer that doesn't fit the type is an error.

- `groot.ai.text(..)` answers with the text. `groot.ai.complete(..)` also has the tokens used, the model and why it stopped.
- `groot.ai.stream(ask) { piece => ..; true }` hands you the text as it is written. Return `false` to stop.
- `groot.ai.json(ask, schema)` is `object` for a JSON Schema you only have as text.
- `groot.ai.embed(["one", "two"])` gives one vector for each text. Anthropic has no embeddings, so OpenAI is used and needs its key.
- Images and files go in a message: `messages: [groot.ai.Message.with([.Text { text: "What is this?" }, .Image { data: bytes, mime: "image/png" }])]`. `groot.ai.capabilities(model)` says what a model reads.
- `reasoning: .Some(.High)` sets how hard it thinks. It is lowered to what the model allows, or left out.

## When it goes wrong

A busy provider (408, 429, 500, 502, 503, 504, 529) and one that can't be reached are asked again, 3 times in all, waiting longer each time or as long as the provider says. A request that timed out isn't repeated, since the provider may have done the work and charged for it. One attempt may take 5 minutes. Change these with `attempts` and `timeout_ms`.

`Error` tells apart a wrong call (`Usage`), the provider's refusal of the request (`Api`), the network (`Network`), a model that declines (`Refused`) and an answer that can't be used (`Failed`). `.message()` has the provider's own words, and the kit never adds a key to them. Log it, and answer with `groot.api.internal`, which doesn't repeat it.

A call keeps a worker busy until it ends. Do slow work in a job when many people may ask at once.

## Tests

`groot.ai.Ai.Script` answers from a list and keeps the calls:

```blood
provide { std.Log.Null, groot.ai.Ai.Script([.Ok(groot.ai.Reply.of(Recipe { title: "Soup", steps: ["Boil"] }))]) } {
    assert recipe("soup")?.title == "Soup"
    assert groot.ai.Script.calls().len() == 1
}
```
