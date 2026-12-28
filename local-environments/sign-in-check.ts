// Signs both fake users in through the running website and calls the API with the token each gets.
import { fakeUsers, type FakeUser } from "./fake-users"

const web = process.env.WEB_URL!
const api = process.env.API_URL!
const apiKey = process.env.API_KEY!

async function signIn(user: FakeUser) {
    const jars = new Map<string, Map<string, string>>()
    let url = new URL("/api/auth/new/login", web)
    for (let hop = 0; hop < 12; hop++) {
        const jar = jars.get(url.host) ?? new Map<string, string>()
        jars.set(url.host, jar)
        const res = await fetch(url, {
            redirect: "manual",
            headers: { cookie: [...jar].map(([k, v]) => `${k}=${v}`).join("; ") }
        })
        for (const cookie of res.headers.getSetCookie()) {
            const [name, ...value] = cookie.split(";")[0]!.split("=")
            jar.set(name!, value.join("="))
        }
        const location = res.headers.get("location")
        if (location) {
            url = new URL(location, url)
            if (url.pathname === "/auth/error") throw new Error(`${user.key}: sign-in ended on ${url.search}`)
            continue
        }
        const body = await res.text()
        const link = body.match(new RegExp(`id="${user.key}" href="([^"]+)"`))?.[1]
        if (link) {
            url = new URL(link)
            continue
        }
        if (url.origin !== new URL(web).origin) {
            throw new Error(`${user.key}: stopped at ${url.origin}${url.pathname} with ${res.status}: ${body.slice(0, 200)}`)
        }
        break
    }
    const cookie = [...(jars.get(new URL(web).host) ?? [])].map(([k, v]) => `${k}=${v}`).join("; ")
    return (await fetch(new URL("/api/auth/session", web), { headers: { cookie } })).json() as Promise<any>
}

for (const user of fakeUsers) {
    const session = await signIn(user)
    const token = session?.raidHubAccessToken?.value
    if (!token) throw new Error(`${user.key}: the website has no API token in its session`)
    const role = user.key === "admin" ? "ADMIN" : "USER"
    if (session.user.role !== role) throw new Error(`${user.key}: expected role ${role}, got ${session.user.role}`)
    console.log(`signed in as ${user.name} (${session.user.role})`)
    if (user.key !== "admin") continue

    // The API answers 403 to a token it does not accept; past that check, an empty query is only a bad request.
    const res = await fetch(new URL("/admin/query", api), {
        method: "POST",
        headers: { authorization: `Bearer ${token}`, "x-api-key": apiKey, "content-type": "application/json" },
        body: "{}"
    })
    if (res.status !== 400) throw new Error(`the API did not accept the admin's token (${res.status}): ${(await res.text()).slice(0, 200)}`)
    console.log("the API accepted the token")
}
