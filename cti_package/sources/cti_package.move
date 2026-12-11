module cti_package::cti_package {
    use sui::bag;
    use sui::clock::{Self, Clock};
    use sui::dynamic_field;
    use sui::dynamic_object_field;
    use sui::object::{Self, UID};
    use sui::object_bag;
    use sui::object_table;
    use sui::table;
    use sui::transfer;
    use sui::tx_context::{Self, TxContext};
    use std::vector;

    const E_NOT_MANAGER: u64 = 1;
    const E_NOT_PRODUCER: u64 = 2;
    const E_INVALID_TIER: u64 = 3;
    const E_INVALID_INDEX: u64 = 4;
    const E_DUPLICATE_PRODUCER: u64 = 5;

    public struct ProducerProfile has copy, drop, store {
        address: address,
        reputation: u64,
    }

    public struct RequestLog has store {
        request_count: u64,
        timestamps: vector<u64>,
    }

    public struct Ranking has copy, drop, store {
        cti_index: u64,
        producer: address,
        reputation: u64,
    }

    public struct CTIRecord has store {
        producer: address,
        content: vector<u8>,
        tier: u8,
        created_at_ms: u64,
        requests: table::Table<address, RequestLog>,
    }

    public struct CTIObject has key, store {
        id: UID,
        producer: address,
        content: vector<u8>,
        tier: u8,
        created_at_ms: u64,
        requests: table::Table<address, RequestLog>,
    }

    public struct CTICollection has key {
        id: UID,
        manager: address,
        producers: vector<ProducerProfile>,
        rankings: vector<Ranking>,
        next_cti_index: u64,

        bag_df_entries: bag::Bag,
        bag_dof_entries: object_bag::ObjectBag,
        table_df_entries: table::Table<u64, CTIRecord>,
        table_dof_entries: object_table::ObjectTable<u64, CTIObject>,
    }

    public fun create_cti_collection(ctx: &mut TxContext) {
        let collection = CTICollection {
            id: object::new(ctx),
            manager: tx_context::sender(ctx),
            producers: vector[],
            rankings: vector[],
            next_cti_index: 0,
            bag_df_entries: bag::new(ctx),
            bag_dof_entries: object_bag::new(ctx),
            table_df_entries: table::new(ctx),
            table_dof_entries: object_table::new(ctx),
        };

        transfer::share_object(collection);
    }

    public fun register_producer(
        collection: &mut CTICollection,
        producer: address,
        ctx: &mut TxContext
    ) {
        assert!(
            tx_context::sender(ctx) == collection.manager,
            E_NOT_MANAGER
        );

        let (already_registered, _) =
            find_producer(&collection.producers, producer);

        assert!(!already_registered, E_DUPLICATE_PRODUCER);

        vector::push_back(
            &mut collection.producers,
            ProducerProfile {
                address: producer,
                reputation: 0,
            }
        );
    }

    public fun create_direct_df_cti(
        collection: &mut CTICollection,
        content: vector<u8>,
        tier: u8,
        clock: &Clock,
        ctx: &mut TxContext
    ) {
        let producer = tx_context::sender(ctx);
        verify_producer(collection, producer);
        verify_tier(tier);

        let index = collection.next_cti_index;

        let cti = new_record(
            producer,
            content,
            tier,
            clock,
            ctx
        );

        dynamic_field::add(
            &mut collection.id,
            index,
            cti
        );

        add_ranking(
            &mut collection.rankings,
            index,
            producer
        );

        collection.next_cti_index = index + 1;
    }

    public fun access_direct_df_cti(
        collection: &mut CTICollection,
        cti_index: u64,
        clock: &Clock,
        ctx: &mut TxContext
    ): vector<u8> {
        verify_index(collection, cti_index);

        let consumer = tx_context::sender(ctx);
        let timestamp = clock::timestamp_ms(clock);

		let cti: &mut CTIRecord =
			dynamic_field::borrow_mut(
				&mut collection.id,
				cti_index
			);

        let producer = cti.producer;
        let content = copy_bytes(&cti.content);

        record_request(
            &mut cti.requests,
            consumer,
            timestamp
        );

        increase_reputation(
            &mut collection.producers,
            producer
        );

        update_rankings_for_producer(
            &mut collection.rankings,
            producer,
            get_reputation(&collection.producers, producer)
        );

        content
    }

    public fun create_direct_dof_cti(
        collection: &mut CTICollection,
        content: vector<u8>,
        tier: u8,
        clock: &Clock,
        ctx: &mut TxContext
    ) {
        let producer = tx_context::sender(ctx);
        verify_producer(collection, producer);
        verify_tier(tier);

        let index = collection.next_cti_index;

        let cti = new_object(
            producer,
            content,
            tier,
            clock,
            ctx
        );

        dynamic_object_field::add(
            &mut collection.id,
            index,
            cti
        );

        add_ranking(
            &mut collection.rankings,
            index,
            producer
        );

        collection.next_cti_index = index + 1;
    }

    public fun access_direct_dof_cti(
        collection: &mut CTICollection,
        cti_index: u64,
        clock: &Clock,
        ctx: &mut TxContext
    ): vector<u8> {
        verify_index(collection, cti_index);

        let consumer = tx_context::sender(ctx);
        let timestamp = clock::timestamp_ms(clock);

		let cti: &mut CTIObject =
			dynamic_object_field::borrow_mut(
				&mut collection.id,
				cti_index
			);

        let producer = cti.producer;
        let content = copy_bytes(&cti.content);

        record_request(
            &mut cti.requests,
            consumer,
            timestamp
        );

        increase_reputation(
            &mut collection.producers,
            producer
        );

        update_rankings_for_producer(
            &mut collection.rankings,
            producer,
            get_reputation(&collection.producers, producer)
        );

        content
    }

    public fun create_bag_df_cti(
        collection: &mut CTICollection,
        content: vector<u8>,
        tier: u8,
        clock: &Clock,
        ctx: &mut TxContext
    ) {
        let producer = tx_context::sender(ctx);
        verify_producer(collection, producer);
        verify_tier(tier);

        let index = collection.next_cti_index;

        let cti = new_record(
            producer,
            content,
            tier,
            clock,
            ctx
        );

        bag::add(
            &mut collection.bag_df_entries,
            index,
            cti
        );

        add_ranking(
            &mut collection.rankings,
            index,
            producer
        );

        collection.next_cti_index = index + 1;
    }

    public fun access_bag_df_cti(
        collection: &mut CTICollection,
        cti_index: u64,
        clock: &Clock,
        ctx: &mut TxContext
    ): vector<u8> {
        verify_index(collection, cti_index);

        let consumer = tx_context::sender(ctx);
        let timestamp = clock::timestamp_ms(clock);

		let cti: &mut CTIRecord =
			bag::borrow_mut(
				&mut collection.bag_df_entries,
				cti_index
			);

        let producer = cti.producer;
        let content = copy_bytes(&cti.content);

        record_request(
            &mut cti.requests,
            consumer,
            timestamp
        );

        increase_reputation(
            &mut collection.producers,
            producer
        );

        update_rankings_for_producer(
            &mut collection.rankings,
            producer,
            get_reputation(&collection.producers, producer)
        );

        content
    }

    public fun create_bag_dof_cti(
        collection: &mut CTICollection,
        content: vector<u8>,
        tier: u8,
        clock: &Clock,
        ctx: &mut TxContext
    ) {
        let producer = tx_context::sender(ctx);
        verify_producer(collection, producer);
        verify_tier(tier);

        let index = collection.next_cti_index;

        let cti = new_object(
            producer,
            content,
            tier,
            clock,
            ctx
        );

		object_bag::add(
			&mut collection.bag_dof_entries,
			index,
			cti
		);

        add_ranking(
            &mut collection.rankings,
            index,
            producer
        );

        collection.next_cti_index = index + 1;
    }
	
	public fun access_bag_dof_cti(
    collection: &mut CTICollection,
    cti_index: u64,
    clock: &Clock,
    ctx: &mut TxContext
): vector<u8> {
    verify_index(collection, cti_index);

    let consumer = tx_context::sender(ctx);
    let timestamp = clock::timestamp_ms(clock);

    let cti: &mut CTIObject =
        object_bag::borrow_mut(
            &mut collection.bag_dof_entries,
            cti_index
        );

    let producer = cti.producer;
    let content = copy_bytes(&cti.content);

    record_request(
        &mut cti.requests,
        consumer,
        timestamp
    );

    increase_reputation(
        &mut collection.producers,
        producer
    );

    update_rankings_for_producer(
        &mut collection.rankings,
        producer,
        get_reputation(
            &collection.producers,
            producer
        )
    );

    content
}

    public fun create_table_df_cti(
        collection: &mut CTICollection,
        content: vector<u8>,
        tier: u8,
        clock: &Clock,
        ctx: &mut TxContext
    ) {
        let producer = tx_context::sender(ctx);
        verify_producer(collection, producer);
        verify_tier(tier);

        let index = collection.next_cti_index;

        let cti = new_record(
            producer,
            content,
            tier,
            clock,
            ctx
        );

        table::add(
            &mut collection.table_df_entries,
            index,
            cti
        );

        add_ranking(
            &mut collection.rankings,
            index,
            producer
        );

        collection.next_cti_index = index + 1;
    }

    public fun access_table_df_cti(
        collection: &mut CTICollection,
        cti_index: u64,
        clock: &Clock,
        ctx: &mut TxContext
    ): vector<u8> {
        verify_index(collection, cti_index);

        let consumer = tx_context::sender(ctx);
        let timestamp = clock::timestamp_ms(clock);

        let cti = table::borrow_mut(
            &mut collection.table_df_entries,
            cti_index
        );

        let producer = cti.producer;
        let content = copy_bytes(&cti.content);

        record_request(
            &mut cti.requests,
            consumer,
            timestamp
        );

        increase_reputation(
            &mut collection.producers,
            producer
        );

        update_rankings_for_producer(
            &mut collection.rankings,
            producer,
            get_reputation(&collection.producers, producer)
        );

        content
    }

    public fun create_table_dof_cti(
        collection: &mut CTICollection,
        content: vector<u8>,
        tier: u8,
        clock: &Clock,
        ctx: &mut TxContext
    ) {
        let producer = tx_context::sender(ctx);
        verify_producer(collection, producer);
        verify_tier(tier);

        let index = collection.next_cti_index;

        let cti = new_object(
            producer,
            content,
            tier,
            clock,
            ctx
        );

        object_table::add(
            &mut collection.table_dof_entries,
            index,
            cti
        );

        add_ranking(
            &mut collection.rankings,
            index,
            producer
        );

        collection.next_cti_index = index + 1;
    }

    public fun access_table_dof_cti(
        collection: &mut CTICollection,
        cti_index: u64,
        clock: &Clock,
        ctx: &mut TxContext
    ): vector<u8> {
        verify_index(collection, cti_index);

        let consumer = tx_context::sender(ctx);
        let timestamp = clock::timestamp_ms(clock);

        let cti = object_table::borrow_mut(
            &mut collection.table_dof_entries,
            cti_index
        );

        let producer = cti.producer;
        let content = copy_bytes(&cti.content);

        record_request(
            &mut cti.requests,
            consumer,
            timestamp
        );

        increase_reputation(
            &mut collection.producers,
            producer
        );

        update_rankings_for_producer(
            &mut collection.rankings,
            producer,
            get_reputation(&collection.producers, producer)
        );

        content
    }

    public fun highest_ranked_cti(
        collection: &CTICollection
    ): u64 {
        let length = vector::length(&collection.rankings);
        assert!(length > 0, E_INVALID_INDEX);

        let mut best_index = 0;
        let mut best_score =
            vector::borrow(&collection.rankings, 0).reputation;

        let mut index = 1;

        while (index < length) {
            let ranking =
                vector::borrow(&collection.rankings, index);

            if (ranking.reputation > best_score) {
                best_index = index;
                best_score = ranking.reputation;
            };

            index = index + 1;
        };

        vector::borrow(
            &collection.rankings,
            best_index
        ).cti_index
    }

    /// Returns CTI indexes in descending producer-reputation order.
    /// Ties are resolved by the lower CTI index so the result is deterministic.
    public fun ranked_cti_indices(
        collection: &CTICollection
    ): vector<u64> {
        let mut result = vector[];
        let mut index = 0;
        let length = vector::length(&collection.rankings);

        while (index < length) {
            vector::push_back(
                &mut result,
                vector::borrow(&collection.rankings, index).cti_index
            );
            index = index + 1;
        };

        result
    }

    fun new_record(
        producer: address,
        content: vector<u8>,
        tier: u8,
        clock: &Clock,
        ctx: &mut TxContext
    ): CTIRecord {
        CTIRecord {
            producer,
            content,
            tier,
            created_at_ms: clock::timestamp_ms(clock),
            requests: table::new(ctx),
        }
    }

    fun new_object(
        producer: address,
        content: vector<u8>,
        tier: u8,
        clock: &Clock,
        ctx: &mut TxContext
    ): CTIObject {
        CTIObject {
            id: object::new(ctx),
            producer,
            content,
            tier,
            created_at_ms: clock::timestamp_ms(clock),
            requests: table::new(ctx),
        }
    }

    fun record_request(
        requests: &mut table::Table<address, RequestLog>,
        consumer: address,
        timestamp: u64
    ) {
        if (table::contains(requests, consumer)) {
            let log = table::borrow_mut(requests, consumer);

            log.request_count = log.request_count + 1;
            vector::push_back(
                &mut log.timestamps,
                timestamp
            );
        } else {
            let mut timestamps = vector[];
            vector::push_back(
                &mut timestamps,
                timestamp
            );

            table::add(
                requests,
                consumer,
                RequestLog {
                    request_count: 1,
                    timestamps,
                }
            );
        };
    }

    fun verify_producer(
        collection: &CTICollection,
        producer: address
    ) {
        let (registered, _) =
            find_producer(&collection.producers, producer);

        assert!(registered, E_NOT_PRODUCER);
    }

    fun verify_tier(tier: u8) {
        assert!(tier >= 1 && tier <= 4, E_INVALID_TIER);
    }

    fun verify_index(
        collection: &CTICollection,
        index: u64
    ) {
        assert!(
            index < collection.next_cti_index,
            E_INVALID_INDEX
        );
    }

    fun find_producer(
        producers: &vector<ProducerProfile>,
        producer: address
    ): (bool, u64) {
        let mut index = 0;
        let length = vector::length(producers);

        while (index < length) {
            if (vector::borrow(producers, index).address == producer) {
                return (true, index)
            };

            index = index + 1;
        };

        (false, 0)
    }

    fun increase_reputation(
        producers: &mut vector<ProducerProfile>,
        producer: address
    ) {
        let (registered, index) =
            find_producer(producers, producer);

        assert!(registered, E_NOT_PRODUCER);

        let profile =
            vector::borrow_mut(producers, index);

        profile.reputation =
            profile.reputation + 1;
    }

    fun get_reputation(
        producers: &vector<ProducerProfile>,
        producer: address
    ): u64 {
        let (registered, index) =
            find_producer(producers, producer);

        assert!(registered, E_NOT_PRODUCER);

        vector::borrow(producers, index).reputation
    }

    fun add_ranking(
        rankings: &mut vector<Ranking>,
        cti_index: u64,
        producer: address
    ) {
        vector::push_back(
            rankings,
            Ranking {
                cti_index,
                producer,
                reputation: 0,
            }
        );

        sort_rankings(rankings);
    }

    /// Updates every CTI owned by the producer, then sorts all rankings.
    /// This is necessary because reputation belongs to the producer, not to
    /// only the CTI record that was accessed in the current transaction.
    fun update_rankings_for_producer(
        rankings: &mut vector<Ranking>,
        producer: address,
        reputation: u64
    ) {
        let mut index = 0;
        let length = vector::length(rankings);

        while (index < length) {
            let ranking =
                vector::borrow_mut(rankings, index);

            if (ranking.producer == producer) {
                ranking.reputation = reputation;
            };

            index = index + 1;
        };

        sort_rankings(rankings);
    }

    /// Selection sort in descending reputation order.
    /// Lower CTI indexes break ties deterministically.
    fun sort_rankings(rankings: &mut vector<Ranking>) {
        let length = vector::length(rankings);
        let mut position = 0;

        while (position < length) {
            let mut best = position;
            let mut candidate = position + 1;

            while (candidate < length) {
                let candidate_ranking =
                    vector::borrow(rankings, candidate);
                let best_ranking =
                    vector::borrow(rankings, best);

                let candidate_is_better =
                    candidate_ranking.reputation > best_ranking.reputation ||
                    (candidate_ranking.reputation == best_ranking.reputation &&
                     candidate_ranking.cti_index < best_ranking.cti_index);

                if (candidate_is_better) {
                    best = candidate;
                };

                candidate = candidate + 1;
            };

            if (best != position) {
                vector::swap(rankings, position, best);
            };

            position = position + 1;
        };
    }

    fun copy_bytes(
        bytes: &vector<u8>
    ): vector<u8> {
        let mut copied = vector[];
        let mut index = 0;
        let length = vector::length(bytes);

        while (index < length) {
            let byte =
                *vector::borrow(bytes, index);

            vector::push_back(
                &mut copied,
                byte
            );

            index = index + 1;
        };

        copied
    }
}
