// Stands in for the three bungie.net endpoints sign-in uses. Local only: it believes whoever clicks.
import { fakeUsers } from "./fake-users"

const port = Number(process.env.FAKE_BUNGIE_PORT)
const redirectUri = process.env.BUNGIE_REDIRECT_URI!
const find = (key: string) => fakeUsers.find(u => u.key === key)

Bun.serve({
    port,
    hostname: "127.0.0.1",
    async fetch(req) {
        const url = new URL(req.url)
        const path = url.pathname.toLowerCase()
        console.log(req.method, url.pathname)

        if (path === "/en/oauth/authorize") {
            const state = encodeURIComponent(url.searchParams.get("state") ?? "")
            const links = fakeUsers
                .map(u => `<p><a id="${u.key}" href="${redirectUri}?code=${u.key}&state=${state}">Continue as ${u.name} (${u.key})</a></p>`)
                .join("")
            return new Response(
                `<!doctype html><title>Fake Bungie.net</title><h1>Fake Bungie.net sign-in</h1><p>This is a local stand-in, not Bungie.</p>${links}`,
                { headers: { "content-type": "text/html" } }
            )
        }
        if (path === "/platform/app/oauth/token/") {
            const user = find(new URLSearchParams(await req.text()).get("code") ?? "")
            if (!user) return Response.json({ error: "invalid_grant" }, { status: 400 })
            return Response.json({
                access_token: `fake-access-${user.key}`,
                refresh_token: `fake-refresh-${user.key}`,
                expires_in: 3600,
                refresh_expires_in: 7776000,
                membership_id: user.bungieMembershipId
            })
        }
        if (path === "/platform/user/getmembershipsforcurrentuser/") {
            const user = find((req.headers.get("authorization") ?? "").replace("Bearer fake-access-", ""))
            if (!user) return Response.json({ ErrorCode: 99 }, { status: 401 })
            return Response.json({
                Response: {
                    bungieNetUser: { membershipId: user.bungieMembershipId, uniqueName: user.name },
                    destinyMemberships: [user.destiny]
                }
            })
        }
        return new Response("not found", { status: 404 })
    }
})
console.log("fake bungie on", port)
