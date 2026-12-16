### trit-immune：监听线程起不来时不再“假装在服务”

`server/conn/listen::serve` 的外层监听线程改用 `Builder::spawn`，函数返回 `io::Result<()>`；
`server/http::serve` 用 `?` 上抛。线程起不来时调用方拿到 `Err`，而不是 panic 之后仍收到一个
绑定地址——此前 `Server::serve` 会在“没人在 accept”的情况下返回 `Ok(addr)`，把停服伪装成上线。
