// Runs the real Auth worker under Bun against a local file database and the fake Bungie.
// up.sh copies this into an Auth checkout so that the ./src imports resolve there.
import { createClient } from "@libsql/client"
import { exportJWK, generateKeyPair } from "jose"
import { existsSync, readFileSync, writeFileSync } from "node:fs"
import { MigrationService } from "./src/db/MigrationService"
import { ClientService } from "./src/oauth/ClientService"
import { SessionService } from "./src/sessions/SessionService"
import { WorkerBootstrap } from "./src/WorkerBootstrap"

const stateDir = process.env.AUTH_STATE_DIR!
const port = Number(process.env.AUTH_PORT)
const fakeBungie = process.env.FAKE_BUNGIE_URL!
const webRedirect = process.env.WEB_REDIRECT_URI!
const issuer = `http://127.0.0.1:${port}`

const db = createClient({ url: `file:${stateDir}/auth.db` })
await new MigrationService(db).migrate()

const secretsFile = `${stateDir}/auth-secrets.json`
if (!existsSync(secretsFile)) {
    const { privateKey } = await generateKeyPair("ES256", { extractable: true })
    writeFileSync(
        secretsFile,
        JSON.stringify({
            jwk: await exportJWK(privateKey),
            tokenKey: btoa(String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32)))),
            state: crypto.randomUUID()
        }),
        { mode: 0o600 }
    )
}
const secrets = JSON.parse(readFileSync(secretsFile, "utf8"))

// The admin exists before first sign-in, so their first token already carries the role.
await db.batch(
    [
        "INSERT OR IGNORE INTO profile (id, role, created_at) VALUES ('prf_local_admin', 'ADMIN', 0)",
        "INSERT OR IGNORE INTO bungie_account (bungie_membership_id, profile_id, display_name, created_at) VALUES ('20000002', 'prf_local_admin', 'FakeAdmin#2222', 0)"
    ],
    "write"
)

const clients = new ClientService(db)
const clientFile = `${stateDir}/web-client-id`
let clientId = existsSync(clientFile) ? readFileSync(clientFile, "utf8").trim() : ""
const known = clientId ? await clients.find(clientId) : null
if (!known || !known.redirectUris.includes(webRedirect)) {
    clientId = (await clients.register({ client_name: "RaidHub website (local)", redirect_uris: [webRedirect] })).client_id
    writeFileSync(clientFile, clientId)
}
await clients.setFirstParty(clientId, true)

const realFetch = globalThis.fetch
globalThis.fetch = ((input: any, init?: any) => {
    const url = new URL(typeof input === "string" ? input : (input.url ?? String(input)))
    if (url.hostname === "www.bungie.net") return realFetch(`${fakeBungie}${url.pathname}${url.search}`, init)
    return realFetch(input, init)
}) as typeof fetch

const app = await WorkerBootstrap.build(
    {
        ISSUER: issuer,
        API_AUDIENCE: "https://api.raidhub.io",
        ALLOWED_RESOURCES: "https://api.raidhub.io",
        BUNGIE_REDIRECT_URI: `${issuer}/callback`,
        TURSO_URL: "",
        TURSO_AUTH_TOKEN: "",
        SIGNING_KEY_JWK: JSON.stringify(secrets.jwk),
        SIGNING_KEY_ID: "local",
        BUNGIE_CLIENT_ID: "local-fake",
        BUNGIE_CLIENT_SECRET: "local-fake",
        BUNGIE_API_KEY: "local-fake",
        BUNGIE_TOKEN_KEY: secrets.tokenKey,
        STATE_SECRET: secrets.state,
        // New on every start, so a sign-in left over from before a restart is not silently reused.
        SESSION_SECRET: crypto.randomUUID()
    },
    db
)

Bun.serve({
    port,
    hostname: "127.0.0.1",
    async fetch(req) {
        const res = await app.fetch(req)
        const location = res.headers.get("location")
        const toBungie = location?.startsWith("https://www.bungie.net/")
        const toWebsite = location?.startsWith(webRedirect)
        if (!toBungie && !toWebsite) return res
        const headers = new Headers(res.headers)
        if (toBungie) headers.set("location", location!.replace("https://www.bungie.net", fakeBungie))
        // Forget who signed in once the website has its code, so the next sign-in offers the choice again.
        if (toWebsite) headers.append("set-cookie", `${SessionService.cookieName}=; Path=/; Max-Age=0; Secure; HttpOnly`)
        return new Response(res.body, { status: res.status, headers })
    }
})
console.log("auth worker on", issuer)
