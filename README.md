# LogOps 日志分析服务

基于 Shell 与 Docker 的 Nginx 访问日志分析和一键部署项目。

## 功能

- 解析 Nginx 访问日志
- 统计请求数、独立 IP、状态码和 TOP URL
- 生成 Markdown 报告与 CSV 汇总文件
- 使用 Docker Compose 部署 Nginx 服务
- 支持磁盘、内存和容器健康检查

## 快速开始

```bash
chmod +x *.sh
./init.sh
./deploy.sh





部署成功后访问：

http://localhost:8080

报告地址：

http://localhost:8080/report/report.md
