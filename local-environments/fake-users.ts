export type FakeUser = {
    key: "player" | "admin"
    bungieMembershipId: string
    name: string
    destiny: { membershipId: string; membershipType: number }
    vanity?: string
}

/** The two people the fake Bungie can sign in. up.sh seeds the same ids into the website's database. */
export const fakeUsers: readonly FakeUser[] = [
    {
        key: "player",
        bungieMembershipId: "9010",
        name: "Newo#9010",
        vanity: "newo",
        destiny: { membershipId: "4611686018488107374", membershipType: 3 }
    },
    {
        key: "admin",
        bungieMembershipId: "20000002",
        name: "FakeAdmin#2222",
        destiny: { membershipId: "4611686018400000002", membershipType: 3 }
    }
]
