#define BOOST_TEST_MODULE wasm_dependencies
#include <boost/test/unit_test.hpp>
#include <boost/container/pmr/synchronized_pool_resource.hpp>
#include <boost/container/pmr/vector.hpp>
#include <cstddef>
#include <cstdint>

#if defined(__EMSCRIPTEN_PTHREADS__)
#error "A dependency enabled pthreads for the single-threaded Wasm consumer"
#endif

static_assert(sizeof(void*) == 4 && sizeof(std::size_t) == 4);
static_assert(sizeof(std::int64_t) == 8 && sizeof(double) == 8);

bool star_boost_smoke();
bool star_stdexec_smoke();
bool star_gsl_smoke();
bool star_eigen_smoke();

BOOST_AUTO_TEST_CASE(boost_containers) {
    BOOST_TEST(star_boost_smoke());
}

BOOST_AUTO_TEST_CASE(boost_pool) {
    boost::container::pmr::synchronized_pool_resource pool;
    boost::container::pmr::vector<int> values(&pool);
    values.push_back(42);
    BOOST_TEST(values.front() == 42);
}

BOOST_AUTO_TEST_CASE(stdexec_inline) {
    BOOST_TEST(star_stdexec_smoke());
}

BOOST_AUTO_TEST_CASE(gsl_contracts) {
    BOOST_TEST(star_gsl_smoke());
}

BOOST_AUTO_TEST_CASE(eigen_solve) {
    BOOST_TEST(star_eigen_smoke());
}
