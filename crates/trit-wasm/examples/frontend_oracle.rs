//! 前端验证的原生 oracle。
//!
//! 从 stdin 读 `{ "requests": [{ "op": "evalExpr", "args": [...] }] }`，
//! 在宿主目标上调用与浏览器 WASM 共用同一份 `trit_wasm::api` / `api_belnap`，
//! 把结果写成 `{ "results": [{ "ok": true, "value": "..." } | { "ok": false, "error": "..." }] }`；浏览器端只需证明同一输入下 WASM 与原生输出一致。

use std::io::{self, Read};

use serde_json::{Value, json};

use trit_wasm::{api, api_belnap};

fn arg<'a>(args: &'a [Value], index: usize, op: &str) -> Result<&'a str, String> {
    args.get(index)
        .and_then(Value::as_str)
        .ok_or_else(|| format!("{op} 缺少字符串参数 #{index}"))
}

fn invoke(op: &str, args: &[Value]) -> Result<Result<String, String>, String> {
    let result = match op {
        "evalExpr" => api::eval_expr(arg(args, 0, op)?, arg(args, 1, op)?, arg(args, 2, op)?),
        "truthTable" => api::truth_table(arg(args, 0, op)?, arg(args, 1, op)?),
        "equivalent" => api::equivalent(arg(args, 0, op)?, arg(args, 1, op)?, arg(args, 2, op)?),
        "belnapEval" => api_belnap::eval(arg(args, 0, op)?, arg(args, 1, op)?),
        "belnapTable" => api_belnap::table(arg(args, 0, op)?),
        "belnapEquiv" => api_belnap::equivalent(arg(args, 0, op)?, arg(args, 1, op)?),
        "atpg" => api::atpg(arg(args, 0, op)?, arg(args, 1, op)?),
        other => return Err(format!("未知 op：{other}")),
    };
    Ok(result)
}

fn run() -> Result<Value, String> {
    let mut input = String::new();
    io::stdin()
        .read_to_string(&mut input)
        .map_err(|err| format!("读取 stdin 失败：{err}"))?;
    let root: Value =
        serde_json::from_str(&input).map_err(|err| format!("JSON 解析失败：{err}"))?;
    let requests = root
        .get("requests")
        .and_then(Value::as_array)
        .ok_or_else(|| "缺少 requests 数组".to_string())?;
    let mut results = Vec::with_capacity(requests.len());
    for (index, request) in requests.iter().enumerate() {
        let op = request
            .get("op")
            .and_then(Value::as_str)
            .ok_or_else(|| format!("请求 #{index} 缺少 op"))?;
        let args = request
            .get("args")
            .and_then(Value::as_array)
            .ok_or_else(|| format!("请求 #{index} 缺少 args"))?;
        let result = match invoke(op, args)? {
            Ok(value) => json!({ "ok": true, "value": value }),
            Err(error) => json!({ "ok": false, "error": error }),
        };
        results.push(result);
    }
    Ok(json!({ "results": results }))
}

fn main() {
    match run() {
        Ok(value) => println!("{value}"),
        Err(message) => {
            eprintln!("{message}");
            std::process::exit(1);
        }
    }
}
