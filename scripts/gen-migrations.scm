;; 由 pkgs/storage/migrations/*.sql 生成内嵌迁移数据。
;; 用法：npl run scripts/gen-migrations.scm（从仓库根目录运行；
;;       辅助函数提取到 (storage gen-migrations) 库，npli 不走 package.meta 解析）
;; 实现已提取到 (storage gen-migrations) 库，脚本仅作为入口。
(import (storage gen-migrations))

(generate!)
