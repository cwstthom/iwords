import Foundation

public enum WordsBuildInfo {
    public static let version = "1.0.0-p2"
    public static let dataSchemaVersion = 1
    public static let resourceSHA256: [String:String] = [
        "DICTLINE.GEN": "8f6c0fc84d12859abc863eac84ddd49b7e039503855ca34c1d44a6e78abf7569",
        "INFLECTS.LAT": "dd0f019669719d820f690a6199286f6f54addfb06e959a7592699f8c7e6d2a9b",
        "UNIQUES.LAT": "ed81efca10ec23d96e992724a98538c820f489b6ea3658afb1356ce6d2f7c8e2",
        "ADDONS.LAT": "7a7f40b3020913882e8bfa156ebe01ee3f640b4505ef2b79c8836ef6b8a948fb",
    ]
    public static func versionText() -> String {
        var lines = ["words-swift \(version)", "data-schema \(dataSchemaVersion)"]
        for name in resourceSHA256.keys.sorted() { lines.append("\(name) sha256:\(resourceSHA256[name]!)") }
        return lines.joined(separator: "\n")
    }
}
