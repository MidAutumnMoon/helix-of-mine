use super::*;

#[tokio::test(flavor = "multi_thread")]
async fn forward_delete_closes_completion() -> anyhow::Result<()> {
    // Path completion offers `alpha.txt` for `./al`.
    let dir = tempfile::tempdir()?;
    std::fs::write(dir.path().join("alpha.txt"), "")?;
    let file = dir.path().join("doc.txt");
    std::fs::write(&file, "./alXYZ\n")?;
    let mut app = AppBuilder::new().with_file(&file, None).build()?;
    test_key_sequences(
        &mut app,
        vec![
            (
                Some("4li<C-x>"),
                Some(&|app| assert!(app.editor.last_completion.is_some())),
            ),
            (
                Some("<del>"),
                Some(&|app| {
                    assert!(app.editor.last_completion.is_none());
                    assert_eq!(helix_view::doc!(app.editor).text(), "./alYZ\n");
                }),
            ),
        ],
        false,
    )
    .await
}

#[tokio::test(flavor = "multi_thread")]
async fn completion_keybinding_cycles_menu() -> anyhow::Result<()> {
    use helix_core::hashmap;
    use helix_term::application::Application;
    use helix_term::keymap;
    use helix_view::document::Mode;
    use helix_view::editor::CompleteAction;
    use std::cell::RefCell;

    let dir = tempfile::tempdir()?;
    std::fs::write(dir.path().join("alpha.txt"), "")?;
    std::fs::write(dir.path().join("amaze.txt"), "")?;
    let file = dir.path().join("doc.txt");
    std::fs::write(&file, "./a\n")?;

    let mut config = test_config();
    config.keys.insert(
        Mode::Insert,
        keymap!({ "Insert mode"
            "C-space" => completion,
        }),
    );
    let mut app = AppBuilder::new()
        .with_config(config)
        .with_file(&file, None)
        .build()?;

    let candidates = ["./alpha.txt\n", "./amaze.txt\n"];
    let selected_text = |app: &Application| {
        assert!(matches!(
            app.editor.last_completion,
            Some(CompleteAction::Selected { .. })
        ));
        let text = helix_view::doc!(app.editor).text().to_string();
        assert!(candidates.contains(&text.as_str()), "unexpected: {text:?}");
        text
    };
    let selected = RefCell::new(String::new());
    test_key_sequences(
        &mut app,
        vec![
            (
                Some("2la<C-space>"),
                Some(&|app| {
                    assert!(matches!(
                        app.editor.last_completion,
                        Some(CompleteAction::Triggered)
                    ));
                }),
            ),
            (
                Some("<C-space>"),
                Some(&|app| *selected.borrow_mut() = selected_text(app)),
            ),
            (
                Some("<C-space>"),
                Some(&|app| {
                    let next = selected_text(app);
                    assert_ne!(next, *selected.borrow());
                    *selected.borrow_mut() = next;
                }),
            ),
            (
                Some("<ret>"),
                Some(&|app| {
                    assert!(app.editor.last_completion.is_none());
                    assert_eq!(
                        helix_view::doc!(app.editor).text(),
                        selected.borrow().as_str()
                    );
                }),
            ),
        ],
        false,
    )
    .await
}
