// Turns whatever someone pastes on the fake sign-in page into the real player it names.
import { type FakeUser } from "./fake-users"

export type Player = Omit<FakeUser, "key" | "destiny"> & { destiny: FakeUser["destiny"][] }

/** A vanity name and the Destiny profile whose page it opens. */
export type Vanity = { name: string; destinyMembershipId: string }

export class PlayerLookup {
    constructor(private readonly apiKey: string) {}

    async find(input: string): Promise<{ player: Player; vanity?: Vanity }> {
        const { id, vanity } = await this.id(input.trim())
        const player = /^4611686\d{12}$/.test(id) ? await this.byDestinyId(id) : await this.byBungieId(id)
        return { player, vanity: vanity ? { name: vanity, destinyMembershipId: id } : undefined }
    }

    private async id(input: string): Promise<{ id: string; vanity?: string }> {
        if (/^\d+$/.test(input)) return { id: input }
        const url = URL.parse(input.includes("://") ? input : `https://${input}`)
        if (!url || !/(^|\.)raidhub\.io$/.test(url.hostname)) {
            throw new Error("Paste a Bungie membership id, a Destiny profile id or a raidhub.io profile URL.")
        }
        const [first, second] = url.pathname.split("/").filter(Boolean)
        if (first === "profile" && second && /^\d+$/.test(second)) return { id: second }
        const vanity = first === "user" ? second : first
        if (!vanity || !/^[a-zA-Z0-9]+$/.test(vanity)) throw new Error("That URL is not a player profile.")
        // Vanity names live only in production's database, so ask the public page.
        const page = await (await fetch(`https://raidhub.io/user/${vanity}`)).text()
        const found = page.match(/destinyMembershipId\\?":\\?"(\d+)/)?.[1]
        if (!found) throw new Error(`raidhub.io has no player at /${vanity}.`)
        return { id: found, vanity: vanity.toLowerCase() }
    }

    private async byDestinyId(id: string): Promise<Player> {
        const data = await this.bungie(`Destiny2/254/Profile/${id}/LinkedProfiles/?getAllMemberships=true`)
        return this.player(data.bnetMembership, data.profiles)
    }

    private async byBungieId(id: string): Promise<Player> {
        const data = await this.bungie(`User/GetMembershipsById/${id}/254/`)
        return this.player(data.bungieNetUser, data.destinyMemberships, data.primaryMembershipId)
    }

    private player(account: any, memberships: any[], primaryId?: string): Player {
        if (!account?.membershipId || !memberships?.length) throw new Error("Bungie knows no Destiny account for that id.")
        const isPrimary = (m: any) => (primaryId ? m.membershipId === primaryId : Boolean(m.isCrossSavePrimary))
        return {
            bungieMembershipId: String(account.membershipId),
            name:
                account.uniqueName ??
                account.supplementalDisplayName ??
                account.displayName ??
                String(account.membershipId),
            // Cross save leaves the other platforms' profiles listed, but Bungie has nothing to serve for them.
            destiny: memberships
                .filter(m => !m.crossSaveOverride || m.crossSaveOverride === m.membershipType)
                .sort((a, b) => Number(isPrimary(b)) - Number(isPrimary(a)))
                .map(m => ({ membershipId: String(m.membershipId), membershipType: m.membershipType }))
        }
    }

    private async bungie(path: string): Promise<any> {
        if (!this.apiKey) throw new Error("Looking a player up needs a real Bungie API key in BUNGIE_API_KEY.")
        const res = await fetch(`https://www.bungie.net/Platform/${path}`, { headers: { "X-API-Key": this.apiKey } })
        const body: any = await res.json().catch(() => null)
        if (body?.ErrorCode !== 1) throw new Error(`Bungie: ${body?.Message ?? res.status}`)
        return body.Response
    }
}
