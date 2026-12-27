import Foundation

struct AdvertisementCatalog {
    let noAdvertisement: Advertisement
    let canvassing: Advertisement
    let neighborhoodFlyers: Advertisement
    let clubhouseAdvertisement: Advertisement
    let blockPartySponsorship: Advertisement
    let neighborhoodGazetteAdvertisement: Advertisement
    let townNewspaperAdvertisement: Advertisement
    let socialMediaAdvertisement: Advertisement
    let beachVolleyballSponsorship: Advertisement
    let youthBaseballSponsorship: Advertisement
    let harvestEventSponsorship: Advertisement
    let winterFestivalSponsorship: Advertisement
    let sportsPodcastPartnership: Advertisement
    let fitnessInfluencerPartnership: Advertisement
    let gardeningPodcastPartnership: Advertisement
    let bookReviewerPartnership: Advertisement
    let billboardAdvertisement: Advertisement
    let radioAdvertisement: Advertisement

    let tierZero: AdvertisementTier
    let tierOne: AdvertisementTier
    let tierTwo: AdvertisementTier
    let tierThree: AdvertisementTier
    let smoothieTierFour: AdvertisementTier
    let hotDogTierFour: AdvertisementTier
    let pieTierFour: AdvertisementTier
    let hotCocoaTierFour: AdvertisementTier
    let tierFive: AdvertisementTier

    var tiersByProduct: [ProductID: [AdvertisementTier]] {
        [
            .smoothies: [
                tierZero,
                tierOne,
                tierTwo,
                tierThree,
                smoothieTierFour,
                tierFive
            ],
            .hotDogs: [
                tierZero,
                tierOne,
                tierTwo,
                tierThree,
                hotDogTierFour,
                tierFive
            ],
            .pies: [
                tierZero,
                tierOne,
                tierTwo,
                tierThree,
                pieTierFour,
                tierFive
            ],
            .hotChocolate: [
                tierZero,
                tierOne,
                tierTwo,
                tierThree,
                hotCocoaTierFour,
                tierFive
            ]
        ]
    }

    init(
        productID: ProductID
    ) {
        self.init(product: ProductCatalog().product(for: productID))
    }

    init(
        product: Product
    ) {
        let noAdvertisement = Advertisement(
            id: AdvertisementID(rawValue: "none"),
            name: "No Advertisement",
            smallIcon: .asset("no_advertisement"),
            description: "Your business currently relies on word of mouth.",
            price: 0,
            paymentSchedule: .oneTime,
            demandLevel: 0,
            marketSizeLevel: 0
        )
        self.noAdvertisement = noAdvertisement

        canvassing = Advertisement(
            id: AdvertisementID(rawValue: "canvassing"),
            name: "Door-to-Door Canvassing",
            smallIcon: .asset("canvassing"),
            description: "Spend time introducing your business to the neighborhood.",
            paymentSchedule: .oneTime,
            demandLevel: 2,
            marketSizeLevel: 1,
            dailyTimeRequired: 0.5
        )

        neighborhoodFlyers = Advertisement(
            id: AdvertisementID(rawValue: "neighborhood-flyers"),
            name: "Neighborhood Flyers",
            smallIcon: .asset("neighborhood_flyer"),
            description: "Hang flyers around the neighborhood to promote your business.",
            paymentSchedule: .oneTime,
            demandLevel: 1,
            marketSizeLevel: 1
        )

        clubhouseAdvertisement = Advertisement(
            id: AdvertisementID(rawValue: "clubhouse-advertisement"),
            name: "Neighborhood Clubhouse Ad",
            smallIcon: .asset("clubhouse_advertisement"),
            description: "Pay for weekly advertising space in the neighborhood clubhouse.",
            paymentSchedule: .weekly,
            demandLevel: 1,
            marketSizeLevel: 2
        )

        blockPartySponsorship = Advertisement(
            id: AdvertisementID(rawValue: "block-party-sponsorship"),
            name: "Sponsor the Neighborhood Block Party",
            smallIcon: .asset("block_party_sponsorship"),
            description: "Sponsor the neighborhood block party and introduce your business to the community.",
            paymentSchedule: .oneTime,
            demandLevel: 3,
            marketSizeLevel: 2
        )

        neighborhoodGazetteAdvertisement = Advertisement(
            id: AdvertisementID(rawValue: "neighborhood-gazette-advertisement"),
            name: "Neighborhood Gazette Ad",
            smallIcon: .asset("neighborhood_gazette_advertisement"),
            description: "Run a weekly advertisement in the Neighborhood Gazette.",
            paymentSchedule: .weekly,
            demandLevel: 2,
            marketSizeLevel: 3
        )

        townNewspaperAdvertisement = Advertisement(
            id: AdvertisementID(rawValue: "town-newspaper-advertisement"),
            name: "Town Newspaper Ad",
            smallIcon: .asset("town_newspaper_advertisement"),
            description: "Run a weekly advertisement in the town newspaper.",
            paymentSchedule: .weekly,
            demandLevel: 3,
            marketSizeLevel: 3
        )

        socialMediaAdvertisement = Advertisement(
            id: AdvertisementID(rawValue: "social-media-advertisement"),
            name: "Social Media Ads",
            smallIcon: .asset("social_media_advertisement"),
            description: "Run targeted social media ads throughout the local community.",
            paymentSchedule: .weekly,
            demandLevel: 4,
            marketSizeLevel: 3
        )

        beachVolleyballSponsorship = Advertisement(
            id: AdvertisementID(rawValue: "beach-volleyball-sponsorship"),
            name: "Sponsor a Beach Volleyball Team",
            smallIcon: .asset("beach_volleyball_sponsorship"),
            description: "Sponsor a local beach volleyball team to promote your smoothies.",
            paymentSchedule: .weekly,
            demandLevel: 4,
            marketSizeLevel: 5
        )

        youthBaseballSponsorship = Advertisement(
            id: AdvertisementID(rawValue: "youth-baseball-sponsorship"),
            name: "Sponsor a Youth Baseball Team",
            smallIcon: .asset("youth_baseball_sponsorship"),
            description: "Sponsor a local youth baseball team to promote your hot dogs.",
            paymentSchedule: .weekly,
            demandLevel: 4,
            marketSizeLevel: 5
        )

        harvestEventSponsorship = Advertisement(
            id: AdvertisementID(rawValue: "harvest-event-sponsorship"),
            name: "Sponsor a Harvest Event",
            smallIcon: .asset("harvest_event_sponsorship"),
            description: "Sponsor a local harvest event to promote your pies.",
            paymentSchedule: .weekly,
            demandLevel: 4,
            marketSizeLevel: 5
        )

        winterFestivalSponsorship = Advertisement(
            id: AdvertisementID(rawValue: "winter-festival-sponsorship"),
            name: "Sponsor a Winter Festival",
            smallIcon: .asset("winter_festival_asset"),
            description: "Sponsor a local winter festival and introduce visitors to your hot cocoa.",
            paymentSchedule: .weekly,
            demandLevel: 4,
            marketSizeLevel: 5
        )

        sportsPodcastPartnership = Advertisement(
            id: AdvertisementID(rawValue: "sports-podcast-partnership"),
            name: "Partner with a Sports Podcast",
            smallIcon: .asset("sports_podcast_partnership"),
            description: "Team up with a local sports podcast to promote your hot dogs.",
            paymentSchedule: .weekly,
            demandLevel: 5,
            marketSizeLevel: 4
        )

        fitnessInfluencerPartnership = Advertisement(
            id: AdvertisementID(rawValue: "fitness-influencer-partnership"),
            name: "Partner with a Fitness Influencer",
            smallIcon: .asset("fitness_influencer_partnership"),
            description: "Team up with a local health and fitness influencer to promote your smoothies.",
            paymentSchedule: .weekly,
            demandLevel: 5,
            marketSizeLevel: 4
        )

        gardeningPodcastPartnership = Advertisement(
            id: AdvertisementID(rawValue: "gardening-podcast-partnership"),
            name: "Partner with a Gardening Podcast",
            smallIcon: .asset("gardening_podcast_partnership"),
            description: "Team up with a local gardening podcast to promote your pies.",
            paymentSchedule: .weekly,
            demandLevel: 5,
            marketSizeLevel: 4
        )

        bookReviewerPartnership = Advertisement(
            id: AdvertisementID(rawValue: "book-reviewer-partnership"),
            name: "Partner with a Book Reviewer",
            smallIcon: .asset("book_reviewer_asset"),
            description: "Partner with a local book reviewer to promote hot cocoa as the perfect companion to a good book on a cold day.",
            paymentSchedule: .weekly,
            demandLevel: 5,
            marketSizeLevel: 4
        )

        billboardAdvertisement = Advertisement(
            id: AdvertisementID(rawValue: "billboard-advertisement"),
            name: "Billboard Advertising",
            smallIcon: .asset("billboard_advertisement"),
            description: "Place billboards around town to keep your business visible.",
            paymentSchedule: .weekly,
            demandLevel: 4,
            marketSizeLevel: 4
        )

        radioAdvertisement = Advertisement(
            id: AdvertisementID(rawValue: "radio-advertisement"),
            name: "Radio Advertising",
            smallIcon: .asset("radio_advertisement"),
            description: "Run recurring radio ads to reach customers throughout the local area.",
            paymentSchedule: .weekly,
            demandLevel: 5,
            marketSizeLevel: 5
        )

        tierZero = AdvertisementTier(
            id: AdvertisementTierID(rawValue: "tier-zero"),
            level: 0,
            advertisements: [noAdvertisement],
            product: product,
            requiredLocationTier: .tierOne
        )

        tierOne = AdvertisementTier(
            id: AdvertisementTierID(rawValue: "tier-one"),
            level: 1,
            advertisements: [
                canvassing,
                neighborhoodFlyers,
                clubhouseAdvertisement
            ],
            product: product,
            requiredLocationTier: .tierOne
        )

        tierTwo = AdvertisementTier(
            id: AdvertisementTierID(rawValue: "tier-two"),
            level: 2,
            advertisements: [
                blockPartySponsorship,
                neighborhoodGazetteAdvertisement
            ],
            product: product,
            requiredLocationTier: .tierOne
        )

        tierThree = AdvertisementTier(
            id: AdvertisementTierID(rawValue: "tier-three"),
            level: 3,
            advertisements: [
                townNewspaperAdvertisement,
                socialMediaAdvertisement
            ],
            product: product,
            requiredLocationTier: .tierTwo
        )

        smoothieTierFour = AdvertisementTier(
            id: AdvertisementTierID(rawValue: "smoothie-tier-four"),
            level: 4,
            advertisements: [
                beachVolleyballSponsorship,
                fitnessInfluencerPartnership,
                billboardAdvertisement
            ],
            product: product,
            requiredLocationTier: .tierTwo
        )

        hotDogTierFour = AdvertisementTier(
            id: AdvertisementTierID(rawValue: "hot-dog-tier-four"),
            level: 4,
            advertisements: [
                youthBaseballSponsorship,
                sportsPodcastPartnership,
                billboardAdvertisement
            ],
            product: product,
            requiredLocationTier: .tierTwo
        )

        pieTierFour = AdvertisementTier(
            id: AdvertisementTierID(rawValue: "pie-tier-four"),
            level: 4,
            advertisements: [
                harvestEventSponsorship,
                gardeningPodcastPartnership,
                billboardAdvertisement
            ],
            product: product,
            requiredLocationTier: .tierTwo
        )

        hotCocoaTierFour = AdvertisementTier(
            id: AdvertisementTierID(rawValue: "hot-cocoa-tier-four"),
            level: 4,
            advertisements: [
                winterFestivalSponsorship,
                bookReviewerPartnership,
                billboardAdvertisement
            ],
            product: product,
            requiredLocationTier: .tierTwo
        )

        tierFive = AdvertisementTier(
            id: AdvertisementTierID(rawValue: "tier-five"),
            level: 5,
            advertisements: [radioAdvertisement],
            product: product,
            requiredLocationTier: .tierTwo
        )
    }
}
