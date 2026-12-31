//! 手工运行探针：
//! `zsolve [quad a b c | factor c0 c1 ... | system a b c d e f | prime n | primetest n | fib n | fibsum n | fact n | comb n k | trit n]`
//! 不带参数时打印一组与 Z-Hive 对拍的样例。

use std::env;
use trit_symbolic::{
    Poly, Rat, TritInt, binomial, factorial, fibonacci, fibonacci_sum, is_prime, prime_count_up_to,
    solve_linear_2x2, solve_quadratic,
};

fn main() {
    let args: Vec<String> = env::args().skip(1).collect();
    if args.is_empty() {
        demo();
        return;
    }
    let nums: Vec<i64> = args[1..]
        .iter()
        .map(|s| s.parse::<i64>().expect("参数必须是整数"))
        .collect();
    match args[0].as_str() {
        "quad" if nums.len() == 3 => match solve_quadratic(nums[0], nums[1], nums[2]) {
            Ok(roots) => {
                let text: Vec<String> = roots
                    .iter()
                    .map(|r| format!("{r} (trit {})", r.to_ternary_string()))
                    .collect();
                println!("x = {}", text.join("  或  "));
            }
            Err(e) => println!("无有理根: {e:?}"),
        },
        "factor" => {
            let p = Poly::<TritInt>::from_i64s(&nums);
            println!("{} => {}", p.format(), p.factor_string());
        }
        "system" if nums.len() == 6 => {
            match solve_linear_2x2(nums[0], nums[1], nums[2], nums[3], nums[4], nums[5]) {
                Ok((x, y)) => println!(
                    "x = {x} (trit {}), y = {y} (trit {})",
                    x.to_ternary_string(),
                    y.to_ternary_string()
                ),
                Err(e) => println!("无唯一解: {e:?}"),
            }
        }
        "prime" if nums.len() == 1 => println!(
            "π({}) = {}",
            nums[0],
            prime_count_up_to(nums[0].max(0) as u32)
        ),
        "primetest" if nums.len() == 1 => println!(
            "is_prime({}) = {}",
            nums[0],
            is_prime(nums[0].max(0) as u64)
        ),
        "fib" if nums.len() == 1 => {
            println!("F_{} = {}", nums[0], fibonacci(nums[0].max(0) as u32))
        }
        "fibsum" if nums.len() == 1 => println!(
            "sum(F_1..F_{}) = {}",
            nums[0],
            fibonacci_sum(nums[0].max(0) as u32)
        ),
        "fact" if nums.len() == 1 => {
            println!("{}! = {}", nums[0], factorial(nums[0].max(0) as u32))
        }
        "comb" if nums.len() == 2 => println!(
            "C({},{}) = {}",
            nums[0],
            nums[1],
            binomial(nums[0].max(0) as u32, nums[1].max(0) as u32)
        ),
        "trit" if nums.len() == 1 => {
            let t = TritInt::from_i64(nums[0]);
            println!("{} = {} (balanced ternary)", nums[0], t.to_ternary_string());
        }
        _ => eprintln!(
            "用法: zsolve [demo | quad a b c | factor c0 c1 ... | system a b c d e f | prime n | primetest n | fib n | fibsum n | fact n | comb n k | trit n]"
        ),
    }
}

fn demo() {
    println!("== trit-symbolic: Z-Hive 确定性求解样例（平衡三进制精确整数） ==");
    for (a, b, c) in [(1, -5, 6), (1, 0, -4)] {
        match solve_quadratic(a, b, c) {
            Ok(roots) => {
                let text: Vec<String> = roots
                    .iter()
                    .map(|r| format!("{r}（三进制 {}）", r.to_ternary_string()))
                    .collect();
                println!("quad({a},{b},{c}): x = {}", text.join(" 或 "));
            }
            Err(e) => println!("quad({a},{b},{c}): {e:?}"),
        }
    }
    let p = Poly::<TritInt>::from_i64s(&[-1, 0, 0, 1]);
    println!("factor(x^3 - 1) = {}", p.factor_string());
    let xp1 = Poly::<TritInt>::from_i64s(&[1, 1]);
    println!("expand((x+1)^2) = {}", xp1.mul(&xp1).format());
    println!(
        "d/dx(x^2 - 5x + 6) = {}",
        Poly::<TritInt>::from_i64s(&[6, -5, 1])
            .derivative()
            .format()
    );
    let r = Rat::new(TritInt::from_i64(4), TritInt::from_i64(6)).unwrap();
    println!("4/6 约分 → {r}（三进制 {}）", r.to_ternary_string());
    match solve_linear_2x2(1, 1, 35, 2, 4, 94) {
        Ok((x, y)) => println!("鸡兔同笼(35头94脚): 鸡={x} 兔={y}"),
        Err(e) => println!("system: {e:?}"),
    }
    println!(
        "π(100) = {}, is_prime(101) = {}",
        prime_count_up_to(100),
        is_prime(101)
    );
    println!(
        "F_10 = {}, sum(F_1..F_10) = {}（注意：Z-Hive v1.1 对「前10个斐波那契数之和」错答 55）",
        fibonacci(10).to_i64().unwrap(),
        fibonacci_sum(10).to_i64().unwrap()
    );
    println!(
        "5! = {}, C(6,2) = {}",
        factorial(5).to_i64().unwrap(),
        binomial(6, 2).to_i64().unwrap()
    );
    let w = Rat::<TritInt>::from_i64(2);
    let half = w.div(&Rat::<TritInt>::from_i64(2)).unwrap();
    println!(
        "2 / 2 精确 → {half}；TritInt 校验 13 = {}",
        TritInt::from_i64(13).to_ternary_string()
    );
}
