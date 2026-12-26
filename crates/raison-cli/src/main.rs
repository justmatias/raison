use raison_core::version_banner;
use raison_langs::builtin_languages;

fn main() {
    let language_ids: Vec<&str> = builtin_languages()
        .into_iter()
        .map(|language| language.id)
        .collect();
    println!("{} ({})", version_banner(), language_ids.join(", "));
}
