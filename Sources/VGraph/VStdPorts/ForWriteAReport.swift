/// Given names, not drawings, so a writer never learns what a picture is.
public protocol VForWriteAReport {
    /// `pictures`: a file name per figure, in reading order; empty leaves the figures out.
    func write(_ report: Report, pictures: [String]) -> String
}
