use crate::cli::Args;
impl Default for Args {
    fn default() -> Self {
        Self {
            pairs: String::new(),
            safetensors: String::new(),
            query: "encoder.layer.0.attention.self.query.weight".to_string(),
            threshold: 0.5,
            eval_thresholds: Vec::new(),
            rounds: 8,
            beam_width: 4,
            horizon: 2,
            expand: 256,
            ranker: "policy".to_string(),
            train_ratio: 4,
            cv_folds: 0,
            seed: 7,
            episodes: 8000,
            policy_seed: 7,
            objective: "margin".to_string(),
            guard_keep: "off".to_string(),
            guard_penalty: 0.0,
            guard_margin_penalty: 0.0,
            guard_terminal_zero: false,
            edit_space: "weights".to_string(),
            pair_pool: 32,
            gen_opts: Default::default(),
            eval_pairs: None,
            out: None,
        }
    }
}
