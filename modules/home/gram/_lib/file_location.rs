use std::num::NonZeroU32;

// File links can carry a 1-based location in the query. Split it before URL
// decoding so an encoded question mark in the filename stays literal.
pub(crate) fn file_location(file: &str) -> Option<(&str, NonZeroU32, Option<NonZeroU32>)> {
    let (path, query) = file.split_once('?')?;
    let mut line = None;
    let mut column = None;
    for field in query.split('&') {
        let (key, value) = field.split_once('=')?;
        match key {
            "line" if line.is_none() => line = Some(value.parse::<NonZeroU32>().ok()?),
            // Link openers can send zero when a link specifies only a line.
            "column" if column.is_none() => column = Some(NonZeroU32::new(value.parse().ok()?)),
            _ => return None,
        }
    }
    Some((path, line?, column.flatten()))
}

#[cfg(test)]
mod tests {
    use super::file_location;

    #[test]
    fn recognizes_file_locations() {
        let parse = |url| {
            file_location(url).map(|(path, row, col)| (path, row.get(), col.map(|n| n.get())))
        };
        assert_eq!(
            parse("/flake.nix?line=26&column=1"),
            Some(("/flake.nix", 26, Some(1)))
        );
        assert_eq!(
            parse("/a%20b%3Fc.md?column=3&line=4"),
            Some(("/a%20b%3Fc.md", 4, Some(3)))
        );
        assert_eq!(parse("/a.md?line=2"), Some(("/a.md", 2, None)));
        assert_eq!(parse("/a.md?line=52&column=0"), Some(("/a.md", 52, None)));
        assert_eq!(parse("/a%3Fb.md?column=0&line=52"), Some(("/a%3Fb.md", 52, None)));
    }

    #[test]
    fn leaves_other_file_paths_alone() {
        for url in [
            "/a.md",
            "/a.md:26:1",
            "/a.md%3Fline=26",
            "/a.md?column=1",
            "/a.md?line=0",
            "/a.md?line=3&column=no",
            "/a.md?line=3&column=0&column=2",
            "/a.md?line=3&line=4",
            "/a.md?line=3&other=4",
        ] {
            assert_eq!(file_location(url), None, "{url}");
        }
    }
}
