/* dbi-postgresql native bridge.
 *
 * 当前仓库环境未安装 libpq，因此提供可用性桩：
 *  - npl_pg_available 返回 0
 *  - npl_pg_open 抛出明确错误
 * 生产环境安装 libpq 后，在此文件接入 PQ* API 并把 available 改为 1。
 */
#include "npl/npl.h"
#include <stdint.h>
#include <string.h>

static const char *UNAVAILABLE =
    "dbi-postgresql: 此构建未接入 libpq（请安装 PostgreSQL 客户端开发包并重新构建）";

NplVal npl_pg_available(NplVal ignored)
{
    (void)ignored;
    return npl_fixnum(0);
}

NplVal npl_pg_open(NplVal dsn)
{
    (void)dsn;
    npl_raise_direct(npl_string(UNAVAILABLE, (uint32_t)strlen(UNAVAILABLE)));
    return npl_fixnum(0);
}
