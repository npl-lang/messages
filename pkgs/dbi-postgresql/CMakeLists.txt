cmake_minimum_required(VERSION 3.20)
project(dbi_postgresql C)

# 生产环境需安装 libpq（PostgreSQL 客户端开发包）。
# 未安装时构建桩库：驱动可加载，但 open 会给出明确错误。
find_package(PostgreSQL QUIET)

add_library(dbi_postgresql SHARED src/postgres_bridge.c)
target_include_directories(dbi_postgresql PRIVATE "${NPL_PREFIX}/include")
set_target_properties(dbi_postgresql PROPERTIES
  OUTPUT_NAME dbi_postgresql
  LIBRARY_OUTPUT_DIRECTORY "${NPL_NATIVE_OUTPUT_DIR}")

if(APPLE)
  target_link_options(dbi_postgresql PRIVATE -Wl,-undefined,dynamic_lookup)
else()
  target_link_options(dbi_postgresql PRIVATE -Wl,--unresolved-symbols=ignore-all)
endif()

if(PostgreSQL_FOUND)
  message(STATUS "dbi-postgresql: libpq found at ${PostgreSQL_LIBRARIES}")
  # TODO(P0): 接入 PQconnectdb / PQexecPrepared / PQgetvalue / PQresultErrorField。
else()
  message(STATUS "dbi-postgresql: libpq not found; building availability stub")
endif()
