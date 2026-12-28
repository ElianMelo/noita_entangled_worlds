use std::{fmt::Display, str::FromStr};

use serde::{Deserialize, Deserializer, de::Error};

#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord)]
pub struct Version(pub [u32; 3]);

impl Version {
    /// `files/version.lua` of the mod contains `return "1.2.3"`
    pub fn parse_from_mod(text: &str) -> Option<Self> {
        let version = text.trim().strip_prefix("return \"")?.strip_suffix('"')?;
        version.parse().ok()
    }
}

impl FromStr for Version {
    type Err = String;

    fn from_str(s: &str) -> Result<Self, Self::Err> {
        let numbers: Option<Vec<u32>> = s.split('.').map(|n| n.parse().ok()).collect();
        numbers
            .and_then(|n| n.try_into().ok())
            .map(Self)
            .ok_or_else(|| format!("{s:?} isn't a version"))
    }
}

impl Display for Version {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        let [major, minor, patch] = self.0;
        write!(f, "{major}.{minor}.{patch}")
    }
}

impl<'de> Deserialize<'de> for Version {
    fn deserialize<D: Deserializer<'de>>(deserializer: D) -> Result<Self, D::Error> {
        String::deserialize(deserializer)?
            .parse()
            .map_err(D::Error::custom)
    }
}

#[cfg(test)]
mod test {
    use super::Version;

    #[test]
    fn versions_are_parsed_and_compared_as_numbers() {
        let parse = |s: &str| s.parse::<Version>();
        assert_eq!(parse("1.6.802"), Ok(Version([1, 6, 802])));
        assert!(parse("1.6.802") > parse("1.6.99"));
        assert_eq!(parse("1.6.802").unwrap().to_string(), "1.6.802");
        for bad in ["", "1.6", "1.6.8.1", "v1.6.8", "1.6.x"] {
            assert!(parse(bad).is_err(), "{bad}");
        }
        assert_eq!(
            Version::parse_from_mod("return \"1.6.801\"\n"),
            Some(Version([1, 6, 801]))
        );
        assert_eq!(Version::parse_from_mod("1.6.801"), None);
    }
}
