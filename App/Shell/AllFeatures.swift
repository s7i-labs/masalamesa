/// One line for each feature, in order of their names. Git joins the lines that two branches add by itself.
enum AllFeatures {
    nonisolated static let list: [any FeatureParts] = [
        CookingFeature(),
        RecipesFeature(),
        TimersFeature(),
    ]
}
