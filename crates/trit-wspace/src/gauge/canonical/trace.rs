//! 仅测试可见的逐节点事件记录，用来与 Lean `searchBestStatsCountsLayer` 的单节点
//! 折叠对拍：每次进入节点记 `Visit`，三个早退分支各记一个事件，展开节点记
//! `Expand`（`kept` 是去重前候选数），每个候选记 `Branch`，收尾记 `Close`。
//! 生产构建里 `enabled` 恒为 false，所有记录都是空操作。

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(super) enum SearchTraceEvent {
    Visit {
        layer: usize,
    },
    PrefixPrune {
        layer: usize,
    },
    LayerPrune {
        layer: usize,
    },
    Leaf {
        layer: usize,
        improved: bool,
    },
    Expand {
        layer: usize,
        all: usize,
        kept: usize,
    },
    Branch {
        layer: usize,
        deduped: bool,
    },
    Close {
        layer: usize,
    },
}

#[derive(Default)]
pub(super) struct TraceState {
    enabled: bool,
    events: Vec<SearchTraceEvent>,
}

impl TraceState {
    #[cfg(any(test, feature = "lean-trace"))]
    pub(super) fn enable(&mut self) {
        self.enabled = true;
    }
    #[cfg(any(test, feature = "lean-trace"))]
    pub(super) fn events(&self) -> &[SearchTraceEvent] {
        &self.events
    }
    fn push(&mut self, event: SearchTraceEvent) {
        if self.enabled {
            self.events.push(event);
        }
    }

    pub(super) fn visit(&mut self, layer: usize) {
        self.push(SearchTraceEvent::Visit { layer });
    }

    pub(super) fn prefix_prune(&mut self, layer: usize) {
        self.push(SearchTraceEvent::PrefixPrune { layer });
    }

    pub(super) fn layer_prune(&mut self, layer: usize) {
        self.push(SearchTraceEvent::LayerPrune { layer });
    }

    pub(super) fn leaf(&mut self, layer: usize, improved: bool) {
        self.push(SearchTraceEvent::Leaf { layer, improved });
    }

    pub(super) fn expand(&mut self, layer: usize, all: usize, kept: usize) {
        self.push(SearchTraceEvent::Expand { layer, all, kept });
    }

    pub(super) fn branch(&mut self, layer: usize, deduped: bool) {
        self.push(SearchTraceEvent::Branch { layer, deduped });
    }

    pub(super) fn close(&mut self, layer: usize) {
        self.push(SearchTraceEvent::Close { layer });
    }
}
