use super::*;

const STRASSEN: &str = include_str!("../schemes/strassen_2x2x2.json");
const NAIVE: &str = include_str!("../schemes/naive_2x2x2.json");

#[test]
fn parses_samples() {
    let strassen = Scheme::from_json(STRASSEN).expect("样例合法");
    assert_eq!((strassen.m, strassen.n, strassen.k), (2, 2, 2));
    assert_eq!(strassen.rank(), 7);
    let naive = Scheme::from_json(NAIVE).expect("样例合法");
    assert_eq!(naive.rank(), 8);
}

#[test]
fn rejects_bad_shapes_and_floats() {
    let bad_len = r#"{"m":2,"n":2,"k":2,"terms":[{"u":[1],"v":[1,0,0,0],"w":[1,0,0,0]}]}"#;
    assert!(matches!(
        Scheme::from_json(bad_len),
        Err(TensorError::Shape(_))
    ));
    let float = r#"{"m":1,"n":1,"k":1,"terms":[{"u":[0.5],"v":[1],"w":[1]}]}"#;
    assert!(matches!(
        Scheme::from_json(float),
        Err(TensorError::Coefficient(_))
    ));
    let empty = r#"{"m":1,"n":1,"k":1,"terms":[]}"#;
    assert!(matches!(
        Scheme::from_json(empty),
        Err(TensorError::Shape(_))
    ));
    let huge = r#"{"m":18446744073709551615,"n":2,"k":1,"terms":[{"u":[],"v":[],"w":[]}]}"#;
    assert!(matches!(
        Scheme::from_json(huge),
        Err(TensorError::Shape(_))
    ));
}

#[test]
fn kron_doubles_the_size() {
    let strassen = Scheme::from_json(STRASSEN).expect("样例合法");
    let square = strassen.kron(&strassen).expect("复合合法");
    assert_eq!((square.m, square.n, square.k), (4, 4, 4));
    assert_eq!(square.rank(), 49);
}
