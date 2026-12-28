// Stands in for the three bungie.net endpoints sign-in uses. Local only: it believes whoever clicks.
import { Database } from "bun:sqlite"
import { fakeUsers } from "./fake-users"
import { PlayerLookup, type Player, type Vanity } from "./player-lookup"

const port = Number(process.env.FAKE_BUNGIE_PORT)
const redirectUri = process.env.BUNGIE_REDIRECT_URI!
const webDir = process.env.WEBAPP_DIR!
const lookup = new PlayerLookup(process.env.BUNGIE_API_KEY ?? "")

/** Sign-in codes: the two fixed users by name, and anyone looked up since start by Bungie id. */
const signable = new Map<string, Player>(fakeUsers.map(u => [u.key, { ...u, destiny: [u.destiny] }]))

const escape = (text: string) => text.replace(/[&<>"]/g, c => `&#${c.charCodeAt(0)};`)

/** The website reads names and Destiny profiles from its own database, which no sign-in fills in. */
async function seed(player: Player) {
    const specs = player.destiny.map((d, i) => `${d.membershipId}:${d.membershipType}${i === 0 ? ":primary" : ""}`)
    const run = Bun.spawn([`${import.meta.dir}/seed-session.sh`, player.bungieMembershipId, ...specs], {
        env: { ...process.env, WEBAPP_DIR: webDir },
        stdout: "ignore",
        stderr: "inherit"
    })
    if ((await run.exited) !== 0) throw new Error("Could not add that player to the website database; see fake-bungie.log.")
    const db = new Database(`${webDir}/prisma/raidhub-sqlite.db`)
    db.run("UPDATE bungie_user SET name = ? WHERE bungie_membership_id = ?", [player.name, player.bungieMembershipId])
    db.close()
}

/** Vanity pages are served from the website database, so a name only opens locally once it is stored there. */
function saveVanity({ name, destinyMembershipId }: Vanity) {
    const db = new Database(`${webDir}/prisma/raidhub-sqlite.db`)
    db.run("UPDATE destiny_profile SET vanity = NULL WHERE vanity = ?", [name])
    db.run("UPDATE destiny_profile SET vanity = ? WHERE destiny_membership_id = ?", [name, destinyMembershipId])
    db.close()
}

async function codeFor(input: string) {
    const { player, vanity } = await lookup.find(input)
    // A fixed user's profile stays theirs, so it cannot end up split across two accounts.
    const fixed = fakeUsers.find(u => player.destiny.some(d => d.membershipId === u.destiny.membershipId))
    if (!fixed) await seed(player)
    if (vanity) saveVanity(vanity)
    if (fixed) return fixed.key
    signable.set(player.bungieMembershipId, player)
    return player.bungieMembershipId
}

for (const user of fakeUsers) {
    await seed(signable.get(user.key)!)
    if (user.vanity) saveVanity({ name: user.vanity, destinyMembershipId: user.destiny.membershipId })
}

function signInPage(state: string, error?: string) {
    const links = fakeUsers
        .map(u => `<p><a id="${u.key}" href="${redirectUri}?code=${u.key}&state=${encodeURIComponent(state)}">Continue as ${u.name} (${u.key})</a></p>`)
        .join("")
    return new Response(
        `<!doctype html><meta charset="utf-8"><title>Fake Bungie.net</title><h1>Fake Bungie.net sign-in</h1><p>This is a local stand-in, not Bungie.</p>${links}
<form action="/pick"><input type="hidden" name="state" value="${escape(state)}">
<label>Or sign in as any player<br><input name="player" size="60" required placeholder="Bungie membership id, Destiny profile id or raidhub.io URL"></label>
<button>Sign in</button></form>${error ? `<p role="alert">${escape(error)}</p>` : ""}`,
        { headers: { "content-type": "text/html; charset=utf-8" } }
    )
}

Bun.serve({
    port,
    hostname: "127.0.0.1",
    async fetch(req) {
        const url = new URL(req.url)
        const path = url.pathname.toLowerCase()
        console.log(req.method, url.pathname)

        if (path === "/en/oauth/authorize") return signInPage(url.searchParams.get("state") ?? "")
        if (path === "/pick") {
            const state = url.searchParams.get("state") ?? ""
            try {
                const code = await codeFor(url.searchParams.get("player") ?? "")
                return Response.redirect(`${redirectUri}?code=${code}&state=${encodeURIComponent(state)}`, 302)
            } catch (error) {
                return signInPage(state, (error as Error).message)
            }
        }
        if (path === "/platform/app/oauth/token/") {
            const code = new URLSearchParams(await req.text()).get("code") ?? ""
            const user = signable.get(code)
            if (!user) return Response.json({ error: "invalid_grant" }, { status: 400 })
            return Response.json({
                access_token: `fake-access-${code}`,
                refresh_token: `fake-refresh-${code}`,
                expires_in: 3600,
                refresh_expires_in: 7776000,
                membership_id: user.bungieMembershipId
            })
        }
        if (path === "/platform/user/getmembershipsforcurrentuser/") {
            const user = signable.get((req.headers.get("authorization") ?? "").replace("Bearer fake-access-", ""))
            if (!user) return Response.json({ ErrorCode: 99 }, { status: 401 })
            return Response.json({
                Response: {
                    bungieNetUser: { membershipId: user.bungieMembershipId, uniqueName: user.name },
                    destinyMemberships: user.destiny
                }
            })
        }
        return new Response("not found", { status: 404 })
    }
})
console.log("fake bungie on", port)
