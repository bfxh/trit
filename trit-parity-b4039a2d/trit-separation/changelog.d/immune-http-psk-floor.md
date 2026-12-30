### Fixed（trit-immune HTTP 写端点：拒绝短/空 PSK）

- `Server::serve` 与 `FleetServer::serve` 在绑定端口前调用 `auth::check_psk`，空密钥或短于 32 字节的 PSK 直接返回 `InvalidInput`，不再带着弱密钥启动写端点；空 PSK 原先会让 `Authorization: Bearer ` 命中空串常量时间比较，等同关闭写认证。
- `server::auth::authorize_write` 增加纵深校验：即使绕过 `serve` 直接调用，短/空 PSK 也会返回 500，而不是放行。
- 更新 HTTP 测试夹具为 32 字节 PSK，并新增短/空 PSK 启动前拒绝与授权层拒绝的回归测试。
